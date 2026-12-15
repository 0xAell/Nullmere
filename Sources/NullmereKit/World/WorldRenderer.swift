import Metal
import NullmereLand
import NullmereModels
import NullmereWorld
import QuartzCore

/// Draws the world in three dimensions from the camera's eye: the land
/// and the mist over what the keeper has never seen, the models standing
/// on it, and the still water over the lake. The land is sent to the GPU
/// once for a map and each model's mesh once; a frame sends only its
/// uniforms, where each model stands and how its parts are posed.
final class WorldRenderer {
    enum Failure: Error, Equatable {
        case missingFunction(String)
        case noCommandQueue
        case noTexture
        case noBuffer
        case noDepthState
    }

    /// One map's land, as the GPU holds it.
    struct Land {
        let map: WorldMap
        let terrain: TerrainMesh
        let vertices: any MTLBuffer
        /// Its triangles chunk by chunk, as `regions` lays them out.
        let indices: any MTLBuffer
        /// The chunks of it a frame draws only when in view.
        let regions: LandRegions
        /// The land's heights, for the water to know how deep it lies.
        let heights: any MTLTexture
    }

    /// One model's mesh, as the GPU holds it.
    struct GPUMesh {
        let vertices: any MTLBuffer
        let indices: any MTLBuffer
        let indexCount: Int
        /// The indices drawn from afar, the fine work left out.
        let coarseCount: Int
    }

    /// What a frame is drawn into away from the screen: for measuring and
    /// for looking at.
    struct Target {
        let colour: any MTLTexture
        let resolved: any MTLTexture
        let depth: any MTLTexture

        var pass: MTLRenderPassDescriptor {
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = colour
            pass.colorAttachments[0].resolveTexture = resolved
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].clearColor = WorldRenderer.night
            pass.colorAttachments[0].storeAction = .multisampleResolve
            pass.depthAttachment.texture = depth
            pass.depthAttachment.loadAction = .clear
            pass.depthAttachment.clearDepth = 1
            pass.depthAttachment.storeAction = .dontCare
            return pass
        }
    }

    static let depthFormat = MTLPixelFormat.depth32Float
    /// Each pixel sampled four times, so edges against the night are clean.
    static let sampleCount = 4

    /// The passes a debug build leaves out, named in NULLMERE_DEBUG_PASSES
    /// (land, furniture, models, water, motes, shadows), to see which draws what.
    /// With the water left out the lake's bed under its deeps is black: the
    /// land leaves it unshaded, as the water covers it (nm_landShade).
    /// The shaders' own parts a debug build leaves out, from the same
    /// list: haze (the distance haze), fog (what the keeper knows), light
    /// (the moon and lamps), grain (the ground's grain), wash (the froth at
    /// the strand): each named NM_NO_<PART> to the compiler.
    static var debugOptions: MTLCompileOptions? { options(leavingOut: leftOut) }

    /// The compile options that leave out the shaders' own parts named
    /// among `left`; nil where none of them is.
    static func options(leavingOut left: Set<String>) -> MTLCompileOptions? {
        let parts = left.intersection(["haze", "fog", "light", "grain", "wash"])
        guard !parts.isEmpty else { return nil }
        let options = MTLCompileOptions()
        options.preprocessorMacros = Dictionary(uniqueKeysWithValues: parts.map { ("NM_NO_\($0.uppercased())", NSNumber(value: 1)) })
        return options
    }

    static let leftOut: Set<String> = {
        #if DEBUG
        Set((ProcessInfo.processInfo.environment["NULLMERE_DEBUG_PASSES"] ?? "").split(separator: ",").map(String.init))
        #else
        []
        #endif
    }()
    /// What lies past the land: the dark.
    static let night = MTLClearColor(red: 0.035, green: 0.04, blue: 0.055, alpha: 1)

    /// Whether a frame is drawn with the day's relief and waves: whenever
    /// the hour sets any of its colours down by the day's curve, from dusk
    /// to dawn's end; never by night.
    static func drawsByDay(_ frame: FrameUniforms) -> Bool {
        frame.groundLight.w > 0
    }

    /// Whether the day's relief and waves are drawn by day at all; the
    /// frame-time tests draw a day without them to tell what they cost.
    var drawsTheDaysDetail = true

    let device: any MTLDevice
    private let commandQueue: any MTLCommandQueue
    private let landPipeline: any MTLRenderPipelineState
    /// The land and the water by day, their relief and waves with them:
    /// pipelines of their own, so the night's frames carry none of it.
    private let landDayPipeline: any MTLRenderPipelineState
    private let waterDayPipeline: any MTLRenderPipelineState
    private let modelPipeline: any MTLRenderPipelineState
    private let waterPipeline: any MTLRenderPipelineState
    private let motePipeline: any MTLRenderPipelineState
    private let skyPipeline: any MTLRenderPipelineState
    /// What stands on the land drawn from the moon, its depth alone.
    private let shadowPipeline: any MTLRenderPipelineState
    /// The moon's shadow map: how near the moon what stands on the land
    /// is first met, texel by texel, drawn afresh each frame it casts.
    private let shadows: any MTLTexture
    private let solid: any MTLDepthStencilState
    private let glassy: any MTLDepthStencilState
    private let pixelFormat: MTLPixelFormat
    private var tiles: (any MTLTexture)?
    /// Each House's colour as the land's shader reads it (see `HousePalette`).
    private let housePalette: any MTLTexture
    /// The ground's detail close to, with its smaller levels (GroundDetail).
    private let groundDetail: any MTLTexture
    private(set) var land: Land?
    private var meshes: [ModelKey: GPUMesh] = [:]
    /// What stands still, as the GPU holds it, and the version it was sent at.
    private var fixed: (buffer: any MTLBuffer, version: Int)?
    /// Where a model's mesh comes from: the library, unless a test says otherwise.
    var meshSource: (ModelKey) -> NullmereModels.Mesh? = { _ in nil }

    init(device: any MTLDevice, library: any MTLLibrary, pixelFormat: MTLPixelFormat) throws {
        func function(_ name: String) throws -> any MTLFunction {
            guard let found = library.makeFunction(name: name) else { throw Failure.missingFunction(name) }
            return found
        }
        func pipeline(_ label: String, _ vertex: String, _ fragment: String, blends: Bool,
                      premultiplied: Bool = false, coverage: Bool = false) throws -> any MTLRenderPipelineState {
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.label = label
            descriptor.vertexFunction = try function(vertex)
            descriptor.fragmentFunction = try function(fragment)
            descriptor.colorAttachments[0].pixelFormat = pixelFormat
            descriptor.depthAttachmentPixelFormat = WorldRenderer.depthFormat
            descriptor.rasterSampleCount = WorldRenderer.sampleCount
            // A fading model's alpha says how many of a pixel's four samples
            // it covers, so smoke, mist and the fallen thin smoothly rather
            // than in a pattern of whole pixels left out.
            descriptor.isAlphaToCoverageEnabled = coverage
            if blends {
                descriptor.colorAttachments[0].isBlendingEnabled = true
                // Motes give light and hide what lies behind them by
                // their own measures: their colour comes already scaled.
                descriptor.colorAttachments[0].sourceRGBBlendFactor = premultiplied ? .one : .sourceAlpha
                descriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
                descriptor.colorAttachments[0].sourceAlphaBlendFactor = .one
                descriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
            }
            return try device.makeRenderPipelineState(descriptor: descriptor)
        }
        landPipeline = try pipeline("Nullmere land", WorldShaders.landVertex, WorldShaders.landFragment, blends: false)
        waterPipeline = try pipeline("Nullmere water", WorldShaders.waterVertex, WorldShaders.waterFragment, blends: true)
        landDayPipeline = try pipeline("Nullmere land by day", WorldShaders.landVertex, WorldShaders.landDayFragment, blends: false)
        waterDayPipeline = try pipeline("Nullmere water by day", WorldShaders.waterVertex, WorldShaders.waterDayFragment, blends: true)
        modelPipeline = try pipeline("Nullmere models", WorldShaders.modelVertex, WorldShaders.modelFragment, blends: false, coverage: true)
        motePipeline = try pipeline("Nullmere motes", WorldShaders.moteVertex, WorldShaders.moteFragment, blends: true, premultiplied: true)
        skyPipeline = try pipeline("Nullmere sky", WorldShaders.skyVertex, WorldShaders.skyFragment, blends: false)
        let shadowDescriptor = MTLRenderPipelineDescriptor()
        shadowDescriptor.label = "Nullmere moon's shadows"
        shadowDescriptor.vertexFunction = try function(WorldShaders.shadowVertex)
        shadowDescriptor.depthAttachmentPixelFormat = WorldRenderer.depthFormat
        shadowPipeline = try device.makeRenderPipelineState(descriptor: shadowDescriptor)
        let map = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: WorldRenderer.depthFormat, width: MoonShadow.side,
                                                           height: MoonShadow.side, mipmapped: false)
        map.usage = [.renderTarget, .shaderRead]
        map.storageMode = .private
        guard let shadows = device.makeTexture(descriptor: map) else { throw Failure.noTexture }
        shadows.label = "Nullmere moon's shadows"
        self.shadows = shadows
        let colours = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba32Float, width: HousePalette.side,
                                                               height: HousePalette.side, mipmapped: false)
        colours.usage = .shaderRead
        colours.storageMode = .shared
        guard let housePalette = device.makeTexture(descriptor: colours) else { throw Failure.noTexture }
        housePalette.label = "Nullmere Houses' colours"
        self.housePalette = housePalette
        let detail = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: GroundDetail.side,
                                                              height: GroundDetail.side, mipmapped: true)
        detail.usage = .shaderRead
        detail.storageMode = .shared
        guard let groundDetail = device.makeTexture(descriptor: detail) else { throw Failure.noTexture }
        groundDetail.label = "Nullmere ground's detail"
        for (level, pixels) in GroundDetail.levels.enumerated() where level < groundDetail.mipmapLevelCount {
            let side = GroundDetail.side >> level
            pixels.withUnsafeBytes { bytes in
                groundDetail.replace(region: MTLRegionMake2D(0, 0, side, side), mipmapLevel: level, withBytes: bytes.baseAddress!, bytesPerRow: side * 4)
            }
        }
        self.groundDetail = groundDetail
        guard let commandQueue = device.makeCommandQueue() else { throw Failure.noCommandQueue }
        commandQueue.label = "Nullmere world"
        let solidDescriptor = MTLDepthStencilDescriptor()
        solidDescriptor.depthCompareFunction = .lessEqual
        solidDescriptor.isDepthWriteEnabled = true
        let glassyDescriptor = MTLDepthStencilDescriptor()
        glassyDescriptor.depthCompareFunction = .lessEqual
        glassyDescriptor.isDepthWriteEnabled = false
        guard let solid = device.makeDepthStencilState(descriptor: solidDescriptor),
              let glassy = device.makeDepthStencilState(descriptor: glassyDescriptor)
        else { throw Failure.noDepthState }
        self.solid = solid
        self.glassy = glassy
        self.commandQueue = commandQueue
        self.device = device
        self.pixelFormat = pixelFormat
        // The game's own colours, until told others.
        setHouses(WorldRenderer.houseColours)
    }

    /// Each House's colour by its sigil, linear, for the land's wash of
    /// whose it is and the line where one House's meets another's.
    func setHouses(_ houses: [Vec4]) {
        let texels = HousePalette.texels(houses)
        texels.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            housePalette.replace(region: MTLRegionMake2D(0, 0, HousePalette.side, HousePalette.side), mipmapLevel: 0,
                                 withBytes: base, bytesPerRow: HousePalette.side * 4 * MemoryLayout<Float>.stride)
        }
    }

    // MARK: The world's data

    /// Sends a map's land to the GPU; a map already there is kept.
    func setLand(_ terrain: TerrainMesh, for map: WorldMap) throws {
        guard land?.map != map else { return }
        let packed = terrain.mesh.packed
        let regions = LandRegions(terrain)
        let indices = regions.indices
        guard let vertexBuffer = device.makeBuffer(bytes: packed, length: packed.count * MemoryLayout<PackedVertex>.stride,
                                                   options: .storageModeShared),
              let indexBuffer = device.makeBuffer(bytes: indices, length: indices.count * MemoryLayout<UInt32>.stride,
                                                  options: .storageModeShared)
        else { throw Failure.noBuffer }
        vertexBuffer.label = "Nullmere land"
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r16Float, width: terrain.columns, height: terrain.rows,
                                                                  mipmapped: false)
        descriptor.usage = .shaderRead
        descriptor.storageMode = .shared
        guard let heights = device.makeTexture(descriptor: descriptor) else { throw Failure.noTexture }
        heights.label = "Nullmere heights"
        let halves = terrain.heights.map { Float16($0) }
        halves.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            heights.replace(region: MTLRegionMake2D(0, 0, terrain.columns, terrain.rows), mipmapLevel: 0, withBytes: base,
                            bytesPerRow: terrain.columns * MemoryLayout<Float16>.stride)
        }
        land = Land(map: map, terrain: terrain, vertices: vertexBuffer, indices: indexBuffer, regions: regions, heights: heights)
        // Another map's furniture is not this one's.
        fixed = nil
    }

    /// Replaces the tile data, creating the texture when the world's size changes.
    func updateTiles(_ bytes: [UInt8], side: Int) throws {
        if tiles == nil || tiles?.width != side {
            let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: side, height: side, mipmapped: false)
            descriptor.usage = .shaderRead
            descriptor.storageMode = .shared
            guard let texture = device.makeTexture(descriptor: descriptor) else { throw Failure.noTexture }
            texture.label = "Nullmere tiles"
            tiles = texture
        }
        guard let tiles, bytes.count == side * side * 4 else { return }
        bytes.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            tiles.replace(region: MTLRegionMake2D(0, 0, side, side), mipmapLevel: 0, withBytes: base, bytesPerRow: side * 4)
        }
    }

    var hasTiles: Bool { tiles != nil }

    /// A model's mesh on the GPU, sent the first time it is drawn.
    func mesh(for key: ModelKey) -> GPUMesh? {
        if let kept = meshes[key] { return kept }
        guard let mesh = meshSource(key), !mesh.isEmpty else { return nil }
        let packed = mesh.packed
        guard let vertices = device.makeBuffer(bytes: packed, length: packed.count * MemoryLayout<PackedVertex>.stride,
                                               options: .storageModeShared),
              let indices = device.makeBuffer(bytes: mesh.indices, length: mesh.indices.count * MemoryLayout<UInt32>.stride,
                                              options: .storageModeShared)
        else { return nil }
        vertices.label = key.description
        let made = GPUMesh(vertices: vertices, indices: indices, indexCount: mesh.indices.count, coarseCount: mesh.coarseIndexCount)
        meshes[key] = made
        return made
    }

    // MARK: Drawing

    func draw(_ frame: FrameUniforms, scene: SceneFrame, in pass: MTLRenderPassDescriptor, to drawable: any CAMetalDrawable) {
        guard let commandBuffer = encode(frame, scene: scene, in: pass) else { return }
        commandBuffer.present(drawable)
        // A frame the GPU couldn't finish, told on the main thread.
        if let onFault {
            commandBuffer.addCompletedHandler { buffer in
                guard buffer.status == .error else { return }
                DispatchQueue.main.async { MainActor.assumeIsolated { onFault() } }
            }
        }
        commandBuffer.commit()
    }

    /// Told of each frame the GPU couldn't finish.
    var onFault: (@MainActor @Sendable () -> Void)?

    private func encode(_ frame: FrameUniforms, scene: SceneFrame, in pass: MTLRenderPassDescriptor) -> (any MTLCommandBuffer)? {
        guard let tiles, let land, let commandBuffer = commandQueue.makeCommandBuffer() else { return nil }
        var uniforms = frame
        let uniformLength = MemoryLayout<FrameUniforms>.stride

        // What stands on the land, kind by kind: what stands still from the
        // buffer kept for it, the rest sent afresh, with the poses of all.
        if scene.fixed.isEmpty {
            fixed = nil
        } else if fixed?.version != scene.fixedVersion {
            let still = scene.fixed.flatMap(\.instances)
            fixed = device.makeBuffer(bytes: still, length: still.count * MemoryLayout<ModelInstance>.stride,
                                      options: .storageModeShared).map { ($0, scene.fixedVersion) }
            fixed?.buffer.label = "Nullmere furniture"
        }
        let instances = scene.batches.flatMap(\.instances)
        let palette = !instances.isEmpty || fixed != nil
            ? device.makeBuffer(bytes: scene.palette, length: scene.palette.count * MemoryLayout<Mat4>.stride, options: .storageModeShared)
            : nil
        let moving = instances.isEmpty ? nil
            : device.makeBuffer(bytes: instances, length: instances.count * MemoryLayout<ModelInstance>.stride, options: .storageModeShared)

        // The moon's shadows first, where it casts them: whatever stands on
        // the land, drawn from the moon, its plain work alone; the frame
        // casts none where nothing was drawn.
        let casting = uniforms.casts && palette != nil && !WorldRenderer.leftOut.contains("shadows")
        if casting, let palette {
            let shadowPass = MTLRenderPassDescriptor()
            shadowPass.depthAttachment.texture = shadows
            shadowPass.depthAttachment.loadAction = .clear
            shadowPass.depthAttachment.clearDepth = 1
            shadowPass.depthAttachment.storeAction = .store
            guard let caster = commandBuffer.makeRenderCommandEncoder(descriptor: shadowPass) else { return nil }
            caster.label = "Nullmere moon's shadows"
            caster.setRenderPipelineState(shadowPipeline)
            caster.setDepthStencilState(solid)
            caster.setCullMode(.none)
            caster.setVertexBytes(&uniforms, length: uniformLength, index: 3)
            caster.setVertexBuffer(palette, offset: 0, index: 2)
            caster.setVertexTexture(tiles, index: 0)
            if let fixed, !WorldRenderer.leftOut.contains("furniture") {
                draw(scene.fixed, from: fixed.buffer, fine: false, runs: scene.fixedRegions?.runs(seenBy: uniforms.shadow), with: caster)
            }
            if let moving, !WorldRenderer.leftOut.contains("models") {
                draw(scene.batches, from: moving, fine: false, with: caster)
            }
            caster.endEncoding()
        } else {
            uniforms.cast(nil)
        }

        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        encoder.setCullMode(.none)
        encoder.setDepthStencilState(solid)
        encoder.setVertexBytes(&uniforms, length: uniformLength, index: 3)
        encoder.setFragmentBytes(&uniforms, length: uniformLength, index: 0)
        encoder.setVertexTexture(tiles, index: 0)
        encoder.setFragmentTexture(tiles, index: 0)
        encoder.setFragmentTexture(shadows, index: 2)
        encoder.setFragmentTexture(housePalette, index: 3)
        // The land's heights, which the land's shading walks for the shadows
        // the land casts, and the water's for its depth.
        encoder.setFragmentTexture(land.heights, index: 1)
        encoder.setFragmentTexture(groundDetail, index: 4)

        // By day, from dusk to dawn's end, the land and the water drawn with
        // the day's relief and waves; by night without them.
        let byDay = drawsTheDaysDetail && WorldRenderer.drawsByDay(uniforms)

        // The land: only its chunks in view.
        if !WorldRenderer.leftOut.contains("land") {
            encoder.setRenderPipelineState(byDay ? landDayPipeline : landPipeline)
            encoder.setVertexBuffer(land.vertices, offset: 0, index: 0)
            for run in land.regions.runs(seenBy: frame.viewProjection) {
                encoder.drawIndexedPrimitives(type: .triangle, indexCount: run.count, indexType: .uint32, indexBuffer: land.indices,
                                              indexBufferOffset: run.lowerBound * MemoryLayout<UInt32>.stride)
            }
        }

        // What stands on it: only the furniture of the regions in view.
        if let palette {
            encoder.setRenderPipelineState(modelPipeline)
            encoder.setVertexBuffer(palette, offset: 0, index: 2)
            if let fixed, !WorldRenderer.leftOut.contains("furniture") {
                draw(scene.fixed, from: fixed.buffer, fine: scene.fine, runs: scene.fixedRegions?.runs(seenBy: frame.viewProjection),
                     with: encoder)
            }
            if let moving, !WorldRenderer.leftOut.contains("models") {
                draw(scene.batches, from: moving, fine: scene.fine, with: encoder)
            }
        }

        // The sky, at the far plane: only where neither land nor any model
        // stands, over the far shore when the view leans past the horizon.
        if !WorldRenderer.leftOut.contains("sky") {
            encoder.setRenderPipelineState(skyPipeline)
            encoder.setDepthStencilState(glassy)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        }

        // The still water over all, last, so what stands in the shallows
        // stands in it.
        if !WorldRenderer.leftOut.contains("water") {
            encoder.setRenderPipelineState(byDay ? waterDayPipeline : waterPipeline)
            encoder.setDepthStencilState(glassy)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        }

        // The motes over all: sparks, dust, smoke, embers, fireflies.
        if !scene.motes.isEmpty, !WorldRenderer.leftOut.contains("motes"),
           let motes = device.makeBuffer(bytes: scene.motes, length: scene.motes.count * MemoryLayout<Mote>.stride,
                                         options: .storageModeShared) {
            encoder.setRenderPipelineState(motePipeline)
            encoder.setVertexBuffer(motes, offset: 0, index: 1)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: scene.motes.count)
        }
        encoder.endEncoding()
        return commandBuffer
    }

    /// Each batch's mesh, once for each of its instances, which lie in
    /// `buffer` one batch after another: with its fine work when the
    /// camera is near, and only those of `runs`, batch by batch, when
    /// given.
    private func draw(_ batches: [ModelBatch], from buffer: any MTLBuffer, fine: Bool, runs: [[Range<Int>]]? = nil,
                      with encoder: any MTLRenderCommandEncoder) {
        let runs = runs?.count == batches.count ? runs : nil
        var first = 0
        for (index, batch) in batches.enumerated() {
            defer { first += batch.instances.count }
            guard !batch.instances.isEmpty, let mesh = mesh(for: batch.key) else { continue }
            let drawn = runs?[index] ?? [0..<batch.instances.count]
            guard !drawn.isEmpty else { continue }
            encoder.setVertexBuffer(mesh.vertices, offset: 0, index: 0)
            for run in drawn where !run.isEmpty && run.upperBound <= batch.instances.count {
                // Within the run, those near enough for their fine work first,
                // then the rest plain; all plain where the frame is far.
                let split = fine ? min(max(batch.fine ?? run.upperBound, run.lowerBound), run.upperBound) : run.lowerBound
                for (part, indexCount) in [(run.lowerBound..<split, mesh.indexCount), (split..<run.upperBound, mesh.coarseCount)] where !part.isEmpty {
                    encoder.setVertexBuffer(buffer, offset: (first + part.lowerBound) * MemoryLayout<ModelInstance>.stride, index: 1)
                    encoder.drawIndexedPrimitives(type: .triangle, indexCount: indexCount, indexType: .uint32,
                                                  indexBuffer: mesh.indices, indexBufferOffset: 0, instanceCount: part.count)
                }
            }
        }
    }

    // MARK: Away from the screen

    /// Somewhere to draw a frame of `width` by `height` pixels away from the
    /// screen; its resolved colour can be read back.
    func makeTarget(width: Int, height: Int) throws -> Target {
        func texture(_ format: MTLPixelFormat, samples: Int, usage: MTLTextureUsage, storage: MTLStorageMode) throws -> any MTLTexture {
            let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: width, height: height, mipmapped: false)
            descriptor.textureType = samples > 1 ? .type2DMultisample : .type2D
            descriptor.sampleCount = samples
            descriptor.usage = usage
            descriptor.storageMode = storage
            guard let made = device.makeTexture(descriptor: descriptor) else { throw Failure.noTexture }
            return made
        }
        return Target(colour: try texture(pixelFormat, samples: WorldRenderer.sampleCount, usage: .renderTarget, storage: .private),
                      resolved: try texture(pixelFormat, samples: 1, usage: [.renderTarget, .shaderRead], storage: .shared),
                      depth: try texture(WorldRenderer.depthFormat, samples: WorldRenderer.sampleCount, usage: .renderTarget,
                                         storage: .private))
    }

    /// Renders one frame into a target and returns how long the GPU spent
    /// on it, in milliseconds: for measuring, not for showing.
    func measureFrame(_ frame: FrameUniforms, scene: SceneFrame = SceneFrame(), into target: Target) -> Double? {
        guard let commandBuffer = encode(frame, scene: scene, in: target.pass) else { return nil }
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        guard commandBuffer.status == .completed else { return nil }
        return (commandBuffer.gpuEndTime - commandBuffer.gpuStartTime) * 1000
    }

    /// A frame's pixels, row by row from the top, four bytes each in the
    /// target's order (blue, green, red, alpha).
    func pixels(_ frame: FrameUniforms, scene: SceneFrame = SceneFrame(), into target: Target) -> [UInt8]? {
        guard measureFrame(frame, scene: scene, into: target) != nil else { return nil }
        let width = target.resolved.width, height = target.resolved.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        bytes.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress else { return }
            target.resolved.getBytes(base, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        }
        return bytes
    }
}

extension WorldRenderer {
    /// Each House's colour by its sigil, as the world's shaders take it:
    /// the interface's own colours, made linear.
    static let houseColours: [Vec4] = Palette.houseRGB.map {
        Vec4(Float(pow($0.red, 2.2)), Float(pow($0.green, 2.2)), Float(pow($0.blue, 2.2)), 1)
    }
}
