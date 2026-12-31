# Voices and the sound of a living country

**Before committing to a cast**, try the [twelve-cue voice comparison](../production/voices.md). It leaves text-only play, directed recordings and modern synthesis open. The [environmental sound tasks](../production/sound.md) can proceed independently.

Characters can speak without requiring every possible campaign to be recorded in advance. The first production target is a small, authored cast for the opening, followed by common encounters whose words are chosen from the same facts that drive the simulation. Subtitles remain complete and readable at every stage. The text and its consequences are authoritative whether a voice is present or not.

## A voice belongs to a person

Give each recurring character a stable cast record containing a performer or licensed synthetic voice, pronunciation guide, language, vocal range, delivery notes, and the rights to use and maintain it. A council member keeps that voice when they appear in a hearing, on a battlefield, or years later. Variation in mood and distance comes from performance directions and the sound mix, not from changing the identity. Casting should cover the range of ages, regions and personalities in the world without assigning an accent to moral alignment.

Use a small set of approved voice profiles for incidental people. Assign one deterministically from the person's persistent identity and retain it across saves. Avoid placing the same voice on adjacent speakers where possible. Important characters get dedicated casts. Offer a setting for voice volume and complete subtitles, speaker names, and captions for meaningful non-speech cues.

### Fixed and generated NPCs

| NPC | Casting | What to record |
|---|---|---|
| Authored recurring characters | A dedicated cast ID for each person, shared across appearances. A second performer or profile needs an explicit recast. | Complete scenes, alternate decisions and short reactions. Record a neutral reference line and pronunciation samples for later sessions. |
| Named people generated for a campaign | Assign a voice from a small regional pool the first time the person is created. Save the cast ID with the person. Promotion, travel and a change of pledge preserve it. | Reusable lines about their trade, duty and immediate condition. Keep variable names, prices and details in the full subtitles. |
| Incidental crowds and unnamed troops | Sample from the local cast pool. Avoid audible repeats when several people speak close together. | Short calls, reactions and nonverbal efforts. Only play a call when the associated event happens. |

For generated people, key the initial assignment by world seed and persistent person ID. Filter by language and the character's vocal age, then use region as a preference and balance the pool among nearby speakers. Freeze the assigned cast ID so changing the pool in a future release leaves past saves consistent. Voices and subtitles can use different languages. Supply a text-only setting as well as the independent voice level.

## Words grounded in the world

The simulation supplies a structured encounter snapshot: who speaks, their knowledge and loyalties, the time of the report, current relationship, the choices available, and the facts the player is entitled to hear. Authored dialogue selects from this snapshot before an audio cue is chosen. A watch report can say a host was last seen near a ridge yesterday, for example, without claiming to know where the host is now. Secrets stay with the people who know them. If a situation has no suitable recorded line, show the authored text silently.

Keep player choices, promises, costs, legal authority and consequences in authored or validated data. Do not let a generated performance invent an order, change a treaty or assert an unverified world fact. Optional generative dialogue, if explored later, needs a constrained fact sheet, explicit knowledge boundaries, a review and validation step, and a text fallback. Cache the approved text and voice together so a reload does not change a promise.

### Line selection in-game

Store a line ID, a subtitle key, a cast ID or eligible pool, delivery, trigger conditions, cooldown, priority and a reference to an approved recording. Resolve variants deterministically per encounter, then avoid repeating the same variant within earshot. A conversation gets priority over town barks. Nearby combat warnings may briefly interrupt barks, while a conversation interrupted by combat keeps its text and choices available. Stop playback when the speaker leaves the scene and reduce crowd chatter during dialogue. Important information remains readable in the journal or subtitles.

Example pilot entries are scripted anchors for recording and review. They illustrate where the full text should carry a variable detail.

| Line ID | Trigger | Spoken line |
|---|---|---|
| `breach.warden.reserve_refused` | An opening character confirms that the reserve is still sealed | “The reserve is sealed. We need a vote before I can open it.” |
| `breach.resident.relief_arrived` | The same resident sees a completed relief delivery | “They made it past the ring. There will be bread tonight.” |
| `watch.messenger.late_report` | An arriving messenger carries a dated report about a known host | “This is where they were when the watch sent me.” The subtitle and report retain the actual location and time. |
| `guard.gate.flood_wait` | A generated guard knows that a crossing is closed by a flood | “The river has the road. The wagons will have to wait.” |
| `merchant.market.low_stock` | A generated merchant has low usable stock | “We’re running short. I can tell you what’s left.” The trade panel shows the real goods and prices. |

## A practical first vertical slice

1. Choose one opening and three recurring characters, including a Bannerwarden, an ordinary resident and a military messenger. Write and review their actual lines in context, including interruptions, alternate outcomes and subtitles.
2. Cast and audition distinct voices. Obtain performer consent and a license that covers the intended synthesis, editing, distribution, future lines and revocation terms. Never clone an identifiable performer without permission. Preserve the casting record and source script with the project.
3. Produce clean, dry lines separately for each speaker. Review pronunciation, emotion, intelligibility and every word. Store versioned audio under stable line IDs with language, speaker, text revision and rights metadata. Bake room, distance and obstruction effects at playback so one clean line works in different places.
4. Add a dialogue player that resolves a line ID to the correct voice and localized text, supports interruption and priorities, and falls back to subtitles if an asset is absent. Preload nearby scenes and keep combat calls short. World simulation continues according to the existing dialogue rules.
5. Play the opening and several procedurally generated campaigns. Check repeated voices, late reports, faction changes, simultaneous speakers, save/reload, subtitles, and quiet or noisy listening conditions. Track repetition and fill the most common missing lines before expanding coverage.

## Regional sound and production

The same location-aware soundscape can mix separately controlled layers for weather, water, wildlife, settlement activity, combat, music and speech. A stream is positioned at the water, a storm masks distant birds, and a wall or interior softens the outside. Develop a small library of long, clean recordings with varied one-shots and seamless transitions. Keep source recordings and licensing records, measure loudness, and audition loops on headphones and speakers. Mix speech above ambience without permanently muting the world. Audio settings should provide independent master, music, effects and voice levels.

Begin with the market-to-highland route, then use the same tags and mixing rules across generated maps. Test a quiet bank, a bridge, woodland, an occupied village, bad weather and a siege. Add more recordings as a coherent library rather than tying the entire soundscape to a single location.

The first audio pass includes field recordings for rain and flowing water. A separate waterfall emitter follows the flood level. Outdoor sound softens as the player crosses a threshold, while an occupied tavern has its own room ambience. The pause menu can set environmental volume independently. [Recording credits](../../assets/audio/CREDITS.md)
