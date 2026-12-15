# The realm

> **Historical manual.** For the current server and its commands, see [The realm](../REALM.md).

How the realm that held the turn-based game's world worked. Play no longer
opens that game: its module (`realm-server/`), its steward and the script
that raised them were deleted on 16 November (docs/rework-plan.md, 3.4,
step B), and its client with them (the link, the in-process realm and
the steward's code, the same day). The rebuilt
realm is `realm/`, the rules inside one SpacetimeDB module with no steward
beside it: [DEVELOPING.md](../DEVELOPING.md) tells how it is built and tested,
and [GO-LIVE.md](../GO-LIVE.md), step 1, how it is published.

- [How it works](#how-it-works)
- [Raising the realm](#raising-the-realm)
- [Keeping the peace](#keeping-the-peace)
- [Going live](#going-live)

## How it works

Nullmere Online is one world shared by every keeper. The realm holds it: a
[SpacetimeDB](https://spacetimedb.com) database, with the module in
`realm-server/` (Rust), and a steward beside it that runs the game's Swift
rules. SpacetimeDB is the realm's authority of record: it knows each keeper
by their identity, keeps the world, and lets no one but the steward write
it. The steward runs the same rules core the clients carry, so there is one
set of rules. A keeper's Mac holds a copy of what their House can see,
carries out their orders at once as the realm will, and takes the realm's
word as final: what chance decides, or what the copy can't see, is told and
drawn as the realm decided it, when it answers, never as the Mac guessed it
(a strike's blows and losses, a ruin's spoils, a new hold's name, a
steward's answer). For development a realm can also be hosted in-process
(`NULLMERE_REALM=local`).

- **Identity.** A keeper's identity is made once and kept in their
  keychain, and never erased by the game, even should the realm's server
  stop taking it. A key the server won't take is kept, never erased or made
  anew: the keeper is told so, plainly, and it is offered again as the realm
  is asked again.
- **A keeper's phone.** A keeper's Mac offers to link a phone by the
  digest of a code it shows (`offer_link`), never the code; the phone, by
  an identity of its own, brings the code (`take_link`), within ten
  minutes and once, and from then on speaks for the keeper as their
  companion. The steward keeps who speaks for whom in the rules' own
  record of the keeper, and writes it to the private `companion` table
  (`link_companions`, the steward's alone) ahead of the publication that
  answers the link; `my_view` and `my_view_parts` show a companion its
  keeper's view, while its requests and answers stay its own. The steward
  takes a companion's requests as its keeper's: a phone comes in as them
  (`accompany`), gives their orders and their readiness, and lets itself
  go (`unlink`, which from the keeper's own Mac lets every device go). It
  refuses a companion what only the keeper's Mac may do: enter at the
  door, seal or take up a keeper by words, or link another device. One
  device leaving takes the keeper away only when none of their others has
  been heard from lately. Codes are sixty bits, so no count of wrong
  guesses is kept: one kept for the whole realm would let anyone stop
  every keeper's linking by guessing. Every view written for the keeper
  carries their record, so their Mac and their phones see the same
  devices linked; a keeper taken to another Mac by their words leaves
  every device linked to the old one behind. A phone needs a realm of
  tongue 13 or later; a Mac of tongue 12 still plays on one.
- **Private tables, views in parts.** The realm's tables are private:
  keepers write requests through reducers and read only their own view and
  replies, through SpacetimeDB views (`my_view`, `my_view_parts`,
  `my_replies`), and the realm's public status. A keeper's view is kept in
  parts as the world is (its map's ground 2,048 tiles to a page and its
  relief whole, a page of 32 of each long list but the relations, and the
  rest; the realm keeps a relation only for two Houses that have dealt, a
  page of them for every 32 Houses by the first of each two, so a page is
  written only as its own Houses deal, and the Sundering's war between the
  shores is the kingdoms', kept once, not pair by pair), and its row
  names the parts that are its own, each with the version it was written
  at, and the list of the pages told alike it takes: a publication writes
  only the parts of each view that changed and lets go of those a view no
  longer has, and a keeper's Mac
  takes only the parts written since it last took them, and decodes only
  those, keeping the rest as it read them, so a pace that moves a few
  companies sends a page of them, not the whole world again, and a
  company exploring sends the pages of ground it explored. What every view
  takes alike (every House's strength and might, the map as one who has
  explored none of it knows it, the view of a keeper of no House in its
  parts) is worked out once a publication, and each view takes every page
  just as it is there as written there: only what is a keeper's own
  (their head, their House, the map they have explored, the companies
  they see) is written for them. Their House and the works under way in
  their holds (what they build, train and heal there), and what allies
  tell them of theirs, go apart from the pages of every House and every
  hold ("own"), so those pages are told alike; and the deeds every House
  has done go in pages of their own, not in the head written at every
  pace. What a pace changes of the head (where the watch's paces stand,
  the draws and the next id, the envoys, marches and gifts on their way)
  goes apart from it too, so a pace writes those few hundred bytes for the
  world and each view rather than every head again; and where the paces
  stand, the same in every view, is told alike, apart from what is on the
  road, each keeper's own, which stands as the paces are walked, a march
  once begun standing as it was begun. What every keeper is
  told alike of the realm as it stands (every House's strength and might,
  the Still Hour's glimpses, the realm's happening) goes apart from it as
  one part told alike, so a House's strength changed at a pace writes
  that part once rather than every keeper's head (at 384 seats, 16 KB a
  keeper at nearly every pace). The rest of what every keeper is told
  alike (the realm's settings, the omens, the Lyceum's questions, the
  charges done, the Sundering) goes in one part told alike too ("realm"),
  what is a keeper's own and seldom changes (their dreams, riddles,
  letters, satchel, the shrines and lairs they know of) in a part of its
  own ("keeps"), and the words they hear in another ("words"), so the
  head, written for every keeper as the watch turns, is the little that
  changes with it (at 384 seats, 248 KB of a turn's heads against 1,244);
  and a House's
  explored ground goes as its runs (how many unseen, how many seen, by
  turns), a few hundred bytes where its bits were 5 KB. The map's ground
  goes as its runs too, its terrain and its features each (how many
  tiles, then which), and its relief apart, each tile's as its difference
  from the one before, in one part every view is told alike, as the lie
  of the land is known however little of the land is: a keeper's own
  pages of the map come to 2 KB where they were 39 as cells, three bytes
  a tile. A company goes as one line ("7,bow,2,3,-1,100,4,0,0,0,1": its
  id, kind, owner, place, health, moves, whether fortified and whether
  it acted, experience and tier, and then what more it has), a fifth of
  what every field named came to. At ninety-six seats a watch's twelve
  paces write 3.2 MB of the world and every view against 22.7, and at 384
  seats a pace 1.0 MB against 8.4; the world itself is 562 KB against
  1,257 (a probe's measure at the fiftieth watch). The pages every
  keeper is told alike, just as a keeper of no House is told them, are
  kept on the server once, as no keeper's, under "~", the page's name and
  the mark of its text, and their names in one list, kept so too under
  "~#" and the mark of its text: each view's row names the list and the
  pages of it the view hasn't, and the view takes every page of it but
  those it has its own of. A page told alike is written once a
  publication rather than once in every view, and named once in the list
  rather than in every view's row: at ninety-six seats a keeper's row
  names a dozen parts where it named some ninety, and a watch's rows come
  to 0.23 MB against 2.3 (a probe's measure at the fiftieth watch). The
  pages and lists no view names are let go. At ninety-six keepers, every view shown whole comes to
  1.0 MB written against 40.6, and a watch's turn to 0.7 MB against 13.5
  (a probe's measure at the fiftieth watch).
- **Requests.** A request carries a nonce of 1 to 64 bytes and at most 4 KB
  besides; a keeper may have 32 requests waiting at most, and the steward
  carries out a few of each keeper's every round, so no one keeper can
  crowd out the rest. A request sent again, after its answer was lost, is
  carried out once. Answers are forgotten ten minutes on, those an earlier
  steward gave too.
- **Rounds.** The steward keeps the world and gives its answers in one
  transaction, so a round it couldn't publish, or a steward stopped
  mid-round, loses and doubles nothing; it says when a round fails, and
  every ten minutes how the realm stands. It subscribes to the requests
  waiting, and a round begins as the server says one has come: a
  fiftieth of a second after, for those sent with it, and a tenth of a
  second after the last round at the soonest, so requests that come
  together are taken together; with no word of them, a round every
  quarter second. It works out a keeper's view only
  when something may have changed it, and sends with it what they heard in
  the last two minutes, the latest sixteen publications' worth at most:
  each publication's worth a part of their view of its own
  (`heard.<version>`), written as it first goes and named by their row as
  long as it is kept, not every batch written again with every view that
  changes (7.9 MB of a watch at ninety-six seats by its fiftieth watch,
  where the batches as they first go come to 0.45 MB and the rows naming
  them 0.19 MB). A
  publication larger than the server takes in one request (2 MiB) goes in
  several calls of about a megabyte, one version each: the world and every
  answer in the first, each keeper's view whole in one of them, so a full
  realm of ninety-six keepers arriving at once is shown the world in a
  few calls a round. A world too big to go with its answers in one call
  (a realm of hundreds of seats: 3.0 MB at 384 by its fiftieth watch)
  goes ahead of that first call, in calls of its own (`send_ahead`) the
  server keeps aside, none of them the world, until the first names every
  part sent ahead and publishes them with its answers in one transaction:
  a steward stopped between them leaves the world as it was, and parts
  sent ahead of a publication that never came are let go. Each answer tells the version its keeper's view is
  written at, or that it isn't, and their Mac waits for that call or for
  none; should a call fail part way, the next round shows the keepers it
  didn't reach their view.
- **Pushed, not asked after.** A keeper's Mac subscribes to everything it
  reads (the status, `my_view`, `my_view_parts` and `my_replies`) and keeps
  the rows the server pushes, as its messages tell them: every row when the
  subscription takes, then each transaction's rows let go and written. While
  those rows come, the Mac takes the status, its view and the answers to its
  requests from them and asks the server nothing: a publication reaches a
  keeper as it is committed, with no request of theirs after it. An answer
  not pushed within two seconds is asked after all the same; a line quiet
  for thirty seconds (the steward publishes at least every twenty) is
  taken for dead and the realm read as before, as it is wherever the line
  can't be kept. On a local SpacetimeDB server, ninety-six keepers' clients
  built as shipped saw the watch turn 0.9 s after the last made ready in
  two runs, as the steward's round took the last readiness in (0.6 to
  1.2 s while it read the requests a quarter second after each round,
  2.2 s asking after their views, before a pace went apart from the head
  and ground went as its runs), and one keeper's words reached every
  other in 0.4 to 0.5 s (0.5 to 0.6 s, 1.2 s); the crowd's 370 and 383
  publications came to 12.5 and 14.4 MB, each in one call, against 42 MB.
- **Many keepers in one process.** A keeper's link never cancels a request
  in flight: a push or a waking ends the wait between its reads early, and
  closing it lets what is in flight finish and go no further. Cancelling a
  request just as it finished could stop Linux's networking for every link
  in the process, as ninety-six links in one test showed. A steward is
  stopped the same way: its round under way finishes, and no other begins.
- **Memory.** The steward keeps in memory only what it needs of the keepers
  there, and the realm forgets a keeper long gone with no seat (away a
  week, or an hour if they never played), their name free again, so
  neither grows with every identity ever heard from.
- **One steward at a time.** The steward takes up the realm where it stands
  after a restart. One steward holds the realm at a time: any other finds
  it held, tries again for two and a half minutes (a steward started again
  waits the minute its old hold takes to lapse), then gives up. A container
  is restarted after it, so stop a second one with `--stop`.
- **Time.** The server stamps each publication by its own clock, so a
  keeper arriving mid-watch sees the watch's true time left, whatever their
  own clock says. If the steward falls silent for a minute, every keeper is
  told the realm stands still, and told again when it returns.
- **Orders on the way.** An order that reached the realm waits there for
  its answer, however long; one that can't reach it within five minutes is
  let go, and its keeper told. Past those five minutes an order is never
  sent again, only asked after, so none is carried out twice. A client asks
  after each answer by its nonce alone, waits for what came of an order by
  its view's version, fetching the parts of its view only once that has
  moved on, and never takes a view older than the one it has, nor one whose
  parts don't all match its row.
- **Being there.** The realm answers each "here" too: a keeper it no longer
  knows, as after it is begun anew, goes back to the front door within half
  a minute, though they give no order. What a server says as it refuses is
  for whoever runs the realm; keepers are told in plain words, never a
  status code.

## Raising the realm

The rebuilt realm is published from GitHub, by **Publish the realm**
(`.github/workflows/realm.yml`), or on your own machine by
`scripts/serve-realm.sh <name>`, which starts SpacetimeDB where nothing
answers and publishes `realm/` to it, its data fresh, as CI's Mac jobs do.
A debug build enters it with `NULLMERE_REALM=http://127.0.0.1:3000/<name>`.

## Keeping the peace

The turn-based game's steward kept the peace as follows. The rebuilt realm
keeps it by its owner's reducers instead: [GO-LIVE.md](../GO-LIVE.md), step 1.

Whoever runs a realm keeps its Words fit to read and forgets keepers who ask.
A line a keeper reports reaches the steward's log with the three lines said
before it and after. The steward reads its orders from the file named by
`NULLMERE_STEWARD_ORDERS`, one to a line:

| Order | Effect |
| --- | --- |
| `remove <line>` | Takes a line away; it stands where it was, as taken away |
| `bar <House> <watches>` | Bars a House from the Words for so many watches; its keeper is told until when, and nothing they write is said |
| `forget <keeper>` | Forgets a keeper who asks it: their name and identity leave the realm's roll, and a steward keeps their House until its age ends |

## Going live

Publishing the realm on maincloud is the first of the five steps in
[GO-LIVE.md](../GO-LIVE.md), each a checklist of commands to paste.
