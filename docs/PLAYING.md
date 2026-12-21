# Playing Nullmere Online

Your first goal is to raise your Keep, train spearmen and clear a barrow.
Your city shares a map with other players. The realm keeps time, so buildings
can finish, armies can come home and rivals can attack while your app is closed.

[First tasks](#your-first-four-tasks) · [Map and keys](#map-and-keys) ·
[Alliances](#alliances-and-the-season) · [iPhone](#your-phone) ·
[Privacy](#who-can-see-what) · [Conduct](#conduct-in-the-realm)

## The launcher

Use an Apple silicon Mac running macOS 26 or later. Turn on Apple Intelligence
in System Settings and let its on-device model finish downloading. If the
launcher is waiting on the model, it checks again when you return to it.

For a local game, follow [realm setup](REALM.md) and
[the build instructions](DEVELOPING.md). Once the tools are installed,
run these from the repository root to start or resume the default local world.

```sh
scripts/serve-realm.sh nullmere
make play
```

Choose **Play**. On your first visit, pick a public name of 3–16 characters
and choose **Found your city**. Start and end with a letter or digit.
Spaces, hyphens and straight apostrophes are allowed inside. Capitalization
alone won't distinguish you from another player.

Your Mac keeps a key for this realm in Keychain. Return with the same Mac
account and realm to continue. If you expected your city and see the name
prompt, first check which realm the app opened. If updates pause, check
that the server is running and let the app reconnect. If the app says it
can't reach the realm, choose **Try again**. Wait for a fresh update before
repeating an order.

**Check the clock.** A new local world starts at 60× by default. A realm day
then takes 24 real minutes, and a new city's three days of peace last only
72 minutes. Days count from the realm's opening. Use the countdowns on
screen, especially on a realm someone else runs.

## Your first four tasks

You start with a Keep, Farm, Sawmill, a commander and enough supplies for
your first upgrade. The task near the top of the map has a **Go** button
when it can point you to the next step. **Claim** each finished task to
collect its reward and reveal the next one.

1. **Keep level 2.** Open **House → Buildings** and choose **Upgrade**
   beside the Keep. Watch the timer. You have one builder until Keep 8.
2. **Barracks.** In **Buildings**, choose **Build** beside the Barracks.
   If you run short, the building lists what you need.
3. **20 soldiers.** In **House → Troops**, scroll past your commander to
   training. The button shows the largest batch you can afford, up to 50
   at Barracks level 1. Training the full batch is useful for the next task.
   Claim once the troops are ready.
4. **Clear a level 1 barrow.** Choose **Go** or press **⌘K**, search for
   `nearest barrow` and select the result. A level 1 barrow has 25 defenders.
   Choose **Attack** when ready. It costs 50 energy. Check **Mail** for
   the result. The survivors still need time to march back.

Next, increase Farm and Sawmill production, build a Quarry and Storehouse,
and raise your Keep to level 3. This opens the Hospital, Wall and Scout
Camp. Select a cairn and **Send a scout** to discover what it holds. For
Keep level 4 and up, first raise the Wall to one level below the Keep
level you want.

## Map and keys

Click a building, army or place for its actions. Hover over a symbol to
read its name or why an order is unavailable. Click the small map to
look elsewhere, or your city's name at the top to come home.

On Mac, an army’s arrow follows its next leg as you turn the map.
**!** marks a threat to your city. **You** includes your travel countdown.
**+3** means three more marches share that caption’s area. Zoom in to
separate nearby routes. Click the ground under the army to inspect it.
VoiceOver uses compass directions, which stay fixed as you turn.
During reconnection, **Last seen** replaces the direction and timer.

| Control | Action |
| --- | --- |
| Drag or scroll with two fingers | Pan the map |
| Pinch, mouse wheel or ⌘-scroll | Zoom |
| Twist or ⌥-drag | Turn the view. Drag vertically with ⌥ to tilt |
| ⌘K or **Find** | Search for actions, places and panels |
| Return in Find | Run the first result immediately. Check the action and quantity first |
| Esc in Find | Close the search |
| ⇧⌘M / ⇧⌘U | Toggle sound / music in the realm. Music needs sound on |
| ⇧⌘W | Return to the launcher and keep your city |
| ⌘Q | Quit the app |

In the launcher, use **← →** to choose, **Return** to open and **Esc** to
go back. **↑ ↓** select a story in **News** or a row in **Settings**.
Open Settings with **⌘,** and change a value with **← →**. With macOS
Keyboard navigation on, **Tab** moves focus and **Space** presses the
focused control.

**News** keeps a local copy of recent stories. **Repository** opens the
source on GitHub. If the launcher reports a crash, **Open the world again**
reconnects you and **Report it** opens a draft issue for you to review.

### Accessibility

In launcher Settings, choose **Text → Larger** or set **Motion** to
**Reduced** or **Still**. **System** follows macOS Reduce Motion. Try
**Resolution → Efficient** and **Frame rate → 30** for a lighter map.
If drawing fails, **Retry map** uses lighter settings.

VoiceOver exposes visible places and armies as buttons on the map. The
rotors are **Your armies**, **Cities**, **Barrows** and **Cairns**. To find
something outside the current view, try **⌘K** and `nearest timber` or
`nearest cairn`.

## Bringing goods home

Search for `nearest grain`, `nearest timber`, `nearest stone` or
`nearest moonsalt` and select **Gather** at a free site. If another army
gets there first, yours returns empty. While yours is working, select its
site and **Call home** to leave early with the share gathered so far.
**Incoming** goods become spendable when the army reaches your city.

**Most Mac march orders send every ready soldier.** This includes gathering,
attacking, reinforcing and joining a rally. Scouting takes one soldier.
Your first Keep allows one army out at a time. Keep levels 5, 11, 17 and
22 each add another slot. An extra slot helps only if you have troops
ready at home.

- **City peace** protects your city from attack. It leaves gatherers exposed.
  Attacking a player's city, calling or joining a rally against it, or
  raiding gatherers ends your own peace. Hunting the Unquiet leaves it intact.
- **House → Troops** lets you heal wounded soldiers, raise troops to higher
  tiers and manage commanders. A commander keeping the city can be captured
  if it falls. Read **Mail** for the outcome.
- **Counsel**, beside a commander, lets you ask about the realm using the
  Mac's on-device model. Check advice against the live costs and timers.
  Review a proposed action before choosing **Do it**.
  [How counsel is checked](COUNSEL.md)
- **House → Today** shows the day's welcome, duties, chests and satchel.
  Claim rewards while available. Unopened crates keep their goods safe
  from plunder.
- **House → Feats** offers the Barrow Road. **Realm → Rankings** holds
  the Lists. Try either to fight without losing soldiers.

## Alliances and the season

Open **Alliance** to join an open alliance or apply to one. Build an
Embassy at Keep 5 to found your own. Use **Ask help** on work under way,
and **Help all** to shorten allies' timers.

On an ally's city, **Reinforce** transfers your soldiers to the ally
permanently on arrival. Sending goods by cart costs a toll and leaves
your army free. Carts cannot be recalled.

For a shared target, choose **Call a rally**. Allies join from **Alliance**
before the muster ends. While the rally forms, the caller can choose
**Cancel rally** and other members can choose **Leave rally**. Both
controls are also in **Alliance** if the target disappears. A lone
caller stands down. After departure, recall is unavailable. The armies
wait for the last one to arrive before fighting. A new truce can turn
the rally back. A passage pact lets two alliances use each other's gates.

Holy sites open after three realm days and the ridge gates after seven.
Open **Alliance → The Moonspire** to contribute. Each **Give** button
sends the amounts beside it, up to 10,000 each of grain, timber and stone.
From stage three, a separate button gives up to 1,000 moonsalt. If your
allies have already covered a resource, the next offer leaves it out.
Check the amounts before giving. You cannot take a contribution back.

The first alliance to finish all five stages wins. Its leader becomes
Lord of the Mere. The Moonspires fall at the season change, and your city
carries on.

A season lasts 28 days at the pace in effect when it begins. Check the
Moonspire countdown on a local realm where the pace may have changed
after the season started. See **Realm → The Mere** for titles and contests.

## Your phone

[Nullmere Companion](DEVELOPING.md) is a separate iPhone build. Both
devices must reach the same realm. A physical iPhone cannot reach your
Mac's local server at `127.0.0.1`.

1. On the Mac, open **House → Today → Link a phone**.
2. Enter the ten-character code in Companion and choose **Link this phone**.
   The code works once within ten real minutes. Keep it private.
3. The phone now acts as you. It can check threats, build, train, study,
   call armies home and claim rewards. It keeps its own key in Keychain.

To revoke another device, use **Let go** beside it in **House → Today**.
To stop playing for the evening, use **⇧⌘W** or **⌘Q**. The **Leave**
button that asks you to type your name is permanent. It unlinks all your
devices and leaves the city on the map under a replacement name.

## Who can see what

- **Everyone** can see your name, online and last-seen status, city location,
  Keep level, power, peace timer and alliance membership. Marches expose
  their owner, route, timing, destination and soldier count. Realm chat is
  public.
- **Alliance members** can see alliance chat, marks, petitions, requests for
  help and rallies. Officers handle applications.
- **Your linked devices** share your stock, building levels, work queues,
  squad composition, cargo and reports. Scouting can reveal defenders.
  A letter is visible to its sender and recipient. An officer's alliance
  letter goes to multiple players.

## Conduct in the realm

Keep rivalries in the game. Do not threaten, harass or impersonate another
player, or share their personal information.

In **Realm → Chat**, check whether you're speaking to the **Realm** or your
**Alliance**. Choose **Report** beside another player's message to send it
and nearby lines to the realm owner for review. The owner can remove a
message or temporarily bar someone from speaking.

For immediate relief, select the player's city and choose **Shut out**.
This hides their chat and stops new letters from them. Use **Let … back in**
on their city to reverse it. Report problems that could harm players
privately to [the project](mailto:ael@mail.grokbot.com). Leave device
keys and link codes out of reports and screenshots.

The [former turn-based manual](history/turn-based-playing.md) is kept for
historical reference.
