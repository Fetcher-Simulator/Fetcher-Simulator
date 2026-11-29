# FETCHER STUDIO

This optional package supplies native spatial multiplayer synthesis and sample playback, its in-game sound editor, MIDI mixer, piano clips, drum machine and personal presets/projects. Procedural synthesis works without prerecorded content. Optional recorded instruments use separate credited content banks. Bardcraft scripts, a client ESP and external sampler plugins are not required.

Current source: package 93 / native synth API 41 / multiplayer protocol 27.
Studio supports 32 parts, reusable multi-track patterns, subtitle sample search
and independent concurrent playback. These native changes require matching client
and server builds; source completion does not publish a release.
Standing grids, seated keyboard/cello NPCs and a seated full-kit drummer are
available, with credited CC BY orchestral, guitar, bass, drum-kit and stage models.
Acoustic/classical physical guitar models are available. More detailed articulation/animation
and wider listening-based sound balancing remain in this part of the roadmap.
See [the roadmap](ROADMAP.md).

## Wind grips and acoustic guitars (package 91)

The flute and clarinet rest farther forward. The flute also shifts toward the
performer's center. Trumpet valves follow the right-hand fingering while the
left hand holds its grip. The animated trumpet needs its split prop assets.
Package 92 adds the textured steel-string acoustic guitar by iam3d_ar and
updates both guitar grips from in-game Pose Tuner exports. It also brings the
clarinet's right hand forward in its rest pose.

## Instrument phrasing and kit motion (package 89)

Trumpet and clarinet lower and tilt through longer rests. Flute lowers while
remaining level. The Pose Tuner shows the playing grip. Violin and cello use
one bounded stroke through held notes and change direction at new attacks.
Head and foot motions get smaller as tempo rises and use half-time above
156 BPM. The guitar and bass playing poses incorporate the latest in-game exports.

The seated stage kit uses the same scale with the ride stand moved inward.
The ride and crash wobble around their center mounts. The upper hi-hat slides
along its shaft with a small vertical bounce. Hi-hat closure also moves the pedal,
while kick notes drive the pedal, beater and head. The complete stage kit needs
the updated client and its stage meshes. Older clients use the static kit.
Studio NPCs keep their hands free of automatically equipped lights.

## Conductor and performer motion (package 88)

On **Band**, set **Leader plays: Off**, then **Conduct: On** for optional
beat-driven arm gestures with a short opening cue and lowered hands on Stop.
The preference saves with the project and supports Undo/Redo. It does not route
an instrument to the leader, lock the camera, move the band or immobilize the
player. Walking yields the arm overrides; gestures resume after standing still.
First-person self gestures are hidden; other clients can still see the conductor.
A leader already assigned to a held instrument keeps that instrument's pose.

During native song/clip playback, performers nod and standing players tap a foot
and sway subtly. The seated full-kit drummer swivels toward recent reaches,
keeping the existing note-driven kick/hi-hat pedals. Seated performers do not
receive standing foot taps. The arm solver compensates for torso motion, while
chairs, stands and actor root positions stay fixed. Guitar/bass/lute attachments
remain stable; their smaller, smoothed sway moves the shoulders behind the grip.
Chest attachment anchors do not follow per-frame idle/pose feedback.

A bounded tempo/beat map accompanies the score for both owners and late listeners.
Gestures use the native audible position, including crop/loop phase, tempo changes
and delayed live-edit activation. Older scores without metadata use a 120 BPM
presentation fallback; raw MIDI maps over 1,025 points also fall back. Gestures
settle on Stop, and bone overrides clear on Finish, lost targets, death or role
changes. This first pass does not recognize playing style, conduct live notes,
add root motion or replace authored instrument articulation.

## Saved formation presets and preview (package 87)

Open **Band > Formation**. Choose **Grid**, **Instrument sections** or **Arc**;
use the Standard/Roomy/Wide spacing presets or adjust **Across spacing**, **Row
depth** and **Leader distance** individually (100–200%). The posture choice on
Band remains separate: Standing or the existing Seated instrument support.
Settings save per project and have normal project Undo/Redo; starting a new song
or loading a sound-check exercise preserves the current formation preference.
Existing projects without settings retain their exact original grid positions.

The numbered top-down preview identifies NPC slots and colors instrument families.
**Automatic band** previews the grouped song parts, including Leader plays and
shared drum lanes. **Bound NPCs** previews the unique NPCs currently assigned to
the band. Sections keep small instrument families together while packing rows in
Strings, Woodwinds, Brass, Keys, Guitars/bass and Percussion order. Arc seats face
the leader. Wider full-drum-kit clearance is retained across presets.

Changing preview settings during playback does not move actors or interrupt sound.
**Create / update auto band** groups/routes the current song and reuses or hires
owned NPCs. **Restage bound NPCs** moves the current bound NPCs, preserving their
identities and routing. Applying placement stops playback and captures the leader's
current location/facing; walking afterward does not drag the formation along.
The existing Band-page Auto NPC band button also honors the saved settings.

Client floor, footprint, headroom and wall checks use the same positions that the
server independently calculates from the bounded preset settings. The server
chooses all X/Y/yaw values; clients supply only checked floor heights. A formation
must fit within 2000 units of the keyboard so its NPCs remain usable. Reduce
spacing/distance or choose another preset if it crosses that boundary. The preview
is a diagram, not a collision-tested world overlay; room obstacles can still reject
placement. Restaging still checks ownership, busy performers and actual native
teleport completion. No free-position dragging, custom-rig seating or conductor
animation is added in this slice.

This checkpoint changes Lua only. Native API 41 and hosted content are unchanged;
only the local port-25567 fixture is updated.

## Source fades, normalization and slice editing (package 86)

In **Samples > Edit waveform**, use the **Fade in / Fade out** sliders, numeric
fields or green lower waveform handles. Values are milliseconds on the source
in playback order, including Reverse. The waveform reflects source gain and edge
fades. Matching full-height guides connect each handle to its source position:
blue trim, purple loop, orange slices and green cursor/fades. Both ramps must fit within the decoded excerpt; a shortened trim/slice
fits inherited ramps to its new length. These are non-destructive playback edits,
not rewritten sound files. Sustain loops use fade-in only on entry and the sound's
release envelope on note-off; source fade-out does not fade every loop wrap.

**Normalize -1 dB** sets source gain from the actual decoded raw peak, including
negative peaks, with at least 1 dB of source headroom. It rounds gain downward
and caps boost at 8x, reporting when a very quiet excerpt remains below target.
Silent/missing/mismatched sources stay unchanged. This is peak normalization,
not loudness matching, a limiter or protection against later mixer/effect boosts.
**Source gain** remains manually adjustable from 0.25x to 8x.

Fade/gain changes and normalization have a local 32-step Undo/Redo history; one
drag is one edit. In the expanded sample editor, the header Undo/Redo and
Ctrl+Z/Ctrl+Shift+Z/Ctrl+Y use that source history. Musical project history stays
separate until **Use sample on part**, which is an ordinary project Undo action.
Preview the edits with Audition; apply them to the part and save the project,
or save/update a named sample or slice kit in the sample library.

To work on one interval, put the cursor in a marked slice and choose **Edit
slice**. It opens an independent, bounded excerpt while keeping the original
kit draft. Edit, preview, assign or save that excerpt as a named sample.
**Back to source** restores the full source and its markers/settings; it does
not merge the extracted sample's edits into every kit slice. Kit-created lanes
and phrases inherit fitted source fades and gain, and can then be edited separately.

Package 86 needs native synth API 41 for fades and cached raw peak information.
Old references without fades keep their existing sound. Old clients report
faded references unavailable instead of silently playing different settings.
Shared/server Lua validation carries the new bounded fields through ordinary
samples, presets, projects and private libraries. No server C++ or hosted-asset
change is needed; this checkpoint updates only the local port-25567 fixture.
The agreed core sample-editing priority is complete; advanced time stretching,
source separation and per-slice override maps inside a saved kit are not added.

## Personal sample library and saved slice kits (package 85)

Open **Samples > Sample library**, or **Sample library / Save kit...** in the
expanded waveform editor. Apply any pending trim first, enter a name, then choose
**Save new sample** or **Save new kit**. Kits need 1–15 ordered markers, with at
least 10ms per slice. The searchable chooser lists both kinds; select an entry,
wait for **Ready**, then preview it, use the sample on the selected part, or make
drum lanes/an original-timing Arrange phrase from its current markers. **Back to
editor** restores the prior normal/expanded view. New lane/phrase creation retains
the original part and uses one Undo.

Each server character can store 64 entries independently of its 16 projects and
personal synth presets. Samples remember source trim, root note, gain, reverse,
one-shot/sustain-loop settings and the exact installed-file hash. Kits also keep
the decoded excerpt length, marker order, sensitivity, minimum gap and snap choice.
These are recipes referencing installed sounds; no audio files are uploaded,
copied, embedded or downloaded. Missing/different files remain unavailable or
mismatched. Banks continue to use their existing sound presets rather than this
raw-excerpt library. Entries can be reused in any project on that character.

**Update saved** replaces the opened entry using its current revision;
**Rename saved** only renames it. **Delete saved** requires a second confirmation
click and keeps the working draft and existing project references intact. A late
open reply cannot replace newer edits or a departed editor. After a request
timeout, refresh before saving again to reconcile any completed server write.
Unsupported stored versions and failed writes preserve prior data.

The Synth header now has **Projects**, opening the same project library without
changing the current sound. Opening Synth/Studio consumes the activation Space
press (and native synthetic Enter) until transport keys are released. Subsequent
Space pause/resume and the existing modifier shortcuts still work.

This checkpoint is Lua-only: native API 40 and the client/server protocol are
unchanged. Only the local port-25567 fixture is updated; no public/VPS rollout or
hosted-content change is included.

## Automatic slicing and arranged phrases (package 84)

In **Samples > Edit waveform**, choose **Detect slices** to suggest attack points.
**Sensitivity** finds stronger or quieter rises; **Minimum gap** sets spacing
between suggested attacks (10–2000ms). Changing either control keeps the current
markers until you click Detect again. **Zero snap** also applies to detection.
Suggestions follow the displayed playback direction, including Reverse.

Drag/delete suggested markers and audition individual slices before applying them.
**Undo detect** restores the markers that existed before the last detection.
If no attacks are found, existing markers are kept. At most 15 markers / 16 slices
are returned; the editor reports omitted attacks and keeps the strongest spaced
ones. Trim a shorter excerpt or increase the gap to reduce their number. This is
an attack-energy heuristic: speech, slow swells and complex mixes may need manual
adjustment. Analysis runs only on request, outside the audio callback, over at
most 30 seconds of decoded audio. No audio files are rewritten or transmitted.

**Create slice lanes** retains the existing blank drum-lane workflow.
**Create phrase** instead creates one linked source clip and placement per slice
on Arrange, starting at the current edit playhead. It preserves source ordering
and trigger timing in seconds through the current tempo map, without snapping
attacks to the drum grid. Use **Play song** for the arranged result. Subsequent
tempo edits move musical placements; the audio itself is not time-stretched.
The original track, sound routing and mixer settings are kept; mute the original
track when comparing its playback with the reconstruction.

Phrase creation is one Undo and saves as ordinary project sample references and
clips. It can extend authored song length independently of Pattern bars. It needs
2–16 free parts within the 32-part limit and respects existing source-clip, note
and song limits; failure keeps the whole original project. A slice longer than
256 piano-roll steps at the current tempo needs more markers or a slower tempo.
This checkpoint updates only the local test fixture. No server C++ or content
asset changes are needed. Reusable user sample libraries remain a follow-up.

## Waveform editing and transport (package 83)

Samples > **Edit waveform** expands the raw-excerpt editor. Fit and Zoom +/-
request fresh 256-bin peaks from the decoded source; wheel zooms and Shift+wheel
pans. The bottom scrollbar pans the visible time range. Blue top handles preview
trim; **Apply trim** commits it. Bottom handles commit the gated sustain loop on
release. Reverse view follows playback direction. Optional **Zero snap** finds a
nearby crossing within 5ms; saved boundaries retain millisecond precision.

Click to position the cursor, then **Add slice at cursor**. Drag orange markers,
remove the selected marker, or **Audition slice**. **Create slice lanes** creates
2–16 ordinary one-shot drum lanes in one Undo, without changing the original part
or writing audio files. Markers need 10ms between boundaries. **Use sample on
part**, then Save, keeps trim/loop edits. Escape restores the normal Samples page.
This editor handles individual file excerpts; multisample banks retain zone-based
instrument behavior. Choosing/trimming/reversing the source resets the local view.

Default transport shortcuts work across Synth and Studio pages when a text field,
chooser or recording tool does not own the keys. Native menu Activate-to-Enter
translation is coalesced with the original Space press:

- **Space:** pause/resume at the current musical position.
- **Shift+Space:** play the entire song from its beginning once, without changing
  the saved ruler-loop setting.
- **Ctrl+Space:** play from the ruler-loop start, respecting its enabled setting.
- **Enter:** play from the current edit playhead.

Pause/resume and live BPM changes use the existing shared score upload/buffered
restart, preserving musical position across listeners. They are not sample-accurate
seamless time stretching. BPM drag, text and +/- controls work during playback;
rapid edits coalesce before rescheduling. End/cancel recording before changing
tempo. Later tempo-map points retain their explicit tempos.

**Pattern bars** sets the shared piano/drum pattern length. **Pattern loop**
repeats Play clips; **Ruler loop: On/Off** controls the independent song loop
shown by Arrange's blue handles. Arrange uses one ruler label row at every zoom.
This checkpoint is local only; no hosted assets or C++ server changes are needed.

## Arrange, shared navigation and chopping (package 82; Lua only)

**Arrange** is the main-tab name for clip arrangement. The same nine tabs stay
visible on Synth and the workstation pages: Synth, Arrange, Song, Mixer, Piano,
Drums, Band, Auto and Samples. Switching pages keeps the current project and
selected sound; the redundant Studio button is removed. The smaller **Keys**
button inside the sound editor changes source type; the top Synth tab navigates.

Imported MIDI parts appear in Arrange from their first note to the end of their
last note, including parts with saved note edits. Click a MIDI region to open
the part in Piano. These regions show the song's existing notes. Use Studio
clips to create movable, reusable placements.

In Arrange's ruler above the track grid:

- Drag the **blue handles** at the ends of the top strip to set loop start/end.
  They snap to whole song bars and enable the loop. The right marker is exclusive:
  markers at bars 2 and 6 repeat bars 2–5. Click **Ruler loop: On/Off** to toggle it.
- Click the ruler to position the **teal playhead**. Drag its small teal top
  handle to move it. The stopped cursor remains visible, and Play song starts
  there. Position snaps to sixteenth-note steps. Seeking during playback
  restarts from that position on the shared server clock; audible playback uses
  the normal score upload/buffering rather than local-only scrubbing.
- Loop edits commit once on mouse release and support Undo/Redo. Playhead
  position is transient, not a saved musical edit. Seeking is disabled during
  takes. Existing note, clip and automation data is preserved; held notes and
  controllers are chased by the existing native offset-start implementation.

Authored songs use their existing loop settings; dragging beyond the song end
can extend it up to 256 bars. Imported MIDI retains its source and stores an
independent bar loop alongside its tempo/meter map (up to 4096 bars within the
30-minute limit). Imported parts are not converted or discarded to set a loop.
With looping enabled, seek positions clamp to that playable loop range.

On **Samples**, **Chop** creates 2, 4, 8 or 16 equal slices of the Ready trimmed
excerpt, one one-shot drum lane per slice, then opens Drums. Paint steps to
sequence them independently. The original part is kept. Slice order follows
the waveform, including Reverse; slice offsets refer to the original installed
file. Loops are removed from slices. Each cut must be at least 10 ms, and every
cut's source start must remain within the first ten minutes. The complete batch
must fit the 32-track limit and is one Undo action. No new audio files are made.
Slices retain the selected part's output route, level and mixer processing, and
save/load as ordinary sample references through the existing shared transport.

Package 82 is Lua-only, using the installed API-38 client. The server Lua update
is also required for bounded shared seek offsets. No client/server C++ rebuild
or new hosted assets are needed. This checkpoint remains local on port 25567.

## Sample editing: loops, reverse and crossfades (package 81 / API 38)

On **Samples**, select a part and browse an installed sound, or click **Edit part
sample** to load that part's existing reference. The waveform shows the decoded
excerpt in playback order. Selecting another sound clears the previous edits.

1. Set **Start / End** in seconds within the source file, then **Apply trim**.
   Excerpts remain limited to 0.01–30 seconds, starting within the first ten
   minutes. Changing the trim clears loop points so stale bounds cannot survive.
2. Toggle **Reverse** to play the excerpt backwards. Pitch/root and envelopes
   still apply. The waveform flips to match what you will hear.
3. Toggle **Loop**. This selects gated playback and starts with the complete
   decoded excerpt, rather than assuming the requested excerpt was all present.
   Set **Loop in / out** in seconds relative to the displayed excerpt, and
   **Crossfade** in milliseconds, then **Apply loop**. Blue lines mark the loop;
   its darker final section is the join into its beginning. The audio before
   loop-in plays once. Reverse uses the same displayed playback-relative points.
4. **Audition** holds the preview note. **Release preview** plays its note-off
   envelope; **Stop preview** clears it. A gated loop repeats through the release
   envelope until silent. It does not jump to the audio after loop-out at key-up.
5. Click **Use sample on part**, then save the project or sound preset. Draft
   browser edits do not change the assigned part until this button is clicked.
   The part keeps its notes, clips, physical output and mixer processing.

Loop length must be at least 10 ms. Crossfade is 0–250 ms, at most half the loop.
The overlapped join shortens each repetition by the crossfade length. Set it to
zero for an unblended boundary, which can click on discontinuous material.
Changing to **One-shot** disables the loop; one-shots retain their normal finite
tail and overlapping hits. Use **Sound** to adjust the gated release envelope.
The root note plays at original speed; pitching changes playback and loop speed.

These edits apply to individual game/voice/music excerpts, not multisample bank
zones. Banks keep their existing instrument maps and recorded articulations.
Edits save as bounded metadata with the original file hash; no game audio is
rewritten or sent over the network. Each listener needs the same installed file.
An invalid/shorter decoded excerpt stays silent on that part, without replacing
it with a synthesizer or stopping unrelated parts. Undo/Redo, project/preset
storage and late-listener snapshots retain the complete playback reference.

Waveform extrema are prepared once on the loader thread, with 256 fixed bins.
Reverse/loop settings reuse the same immutable PCM/cache entry and independent
voice cursors. No file loading, waveform generation or allocation occurs in
the audio callback. The existing 32-entry/256-MiB PCM limits remain unchanged.
The matching API-38 client is required; server changes are Lua only. This
checkpoint is local-only. Chopping and richer waveform editing are next.

## Performance sounds and connected strings (package 80 / API 37)

Priority one is complete at the accepted **usable starting-preset** level.
The November 5 matched-volume thrash and industrial comparisons were accepted;
these are editable band sounds, not exact recreations of commercial recordings.
The credited guitar/bass/kit models, drum mapping, articulation controls,
performer grouping, member/master processing and earlier visual corrections
remain available. Sample editing is the next roadmap priority.

- **Mixer > Sound set:** the nine **Performance** choices cover thrash, modern,
  alternative, doom, industrial, funk, clean, blues and acoustic bands. They
  assign rhythm/lead/bass/kit sounds together and retain Undo. Existing sound
  sets and personal presets are unchanged.
- **Synth > preset bank > Band / Performance:** individual guitar and bass
  starting sounds, including **Connected Clean Guitar**, **Connected Captured Lead**,
  **Natural Finger Bass** and **Connected Finger Bass**.
- **Synth > Guitar > Strings:** **Legato touch** adds a short unpicked touch and
  velocity transition to connected notes. **Recorded release level** blends
  actual note-off samples on banks that provide them. Zero preserves legacy
  behavior. Connect and Voices / tuning choose mono/per-string ownership.
- **Synth > Effects > Captured tightness:** shapes the captured rig's input
  bass cut from 50 Hz at 0% to the reviewed 181 Hz at 100%. Doom uses a broader
  setting; tight rhythm uses a higher setting. Old patches default to 100%.
- **New Song > Band Sound Checks > Connected strings / natural endings:**
  an original editable four-bar comparison. The first three bars use the same
  source as separate picked notes, connected hammer/pull notes and picked
  slides. The fourth exposes separate note endings over finger bass and kit.

The new CC0 Green Guitar bank contains two real picked dynamics/takes, upward
hammer attacks and physical releases. Upward connections use a 3-ms crossfade
into a recorded hammer; downward connections and slides retain source/touch
modeling. This does not claim recorded pull-offs or sampled continuous slides.
Fretting follows connected notes without inventing a right-hand pick.
The CC0 natural finger-bass bank preserves the old body PCM and adds actual
Darkblack release recordings. Picked bass keeps its own source; finger endings
are not applied to unrelated banks. Credits, pins and conversion records ship
with the content. Both banks load on demand within the existing 256-MiB budget.

Release ownership survives the end of a short body recording and follows the
physical string through connected notes. Sustain delays the ending until pedal
up. Duplicate note-offs cannot retrigger it. Eight bounded release tails use
their recorded held-time decay, pass through the common effects/mix chain, and
never steal a held note. Stop/source changes clear them without creating noise.

The captured rig now has an SSE2 implementation with a scalar fallback. The
four-chain native benchmark on the development PC fell from about 0.46 to 0.16
seconds per second of PCM, with the same golden-reference error below 0.000001.
This measures that DSP path, not total game frame rate or unlimited band size.

Loading package 80's new banks requires the API-37 client. Server changes are
Lua only; no C++ server rebuild is required. This checkpoint is installed only
on the local port-25567 fixture. See [acceptance and follow-ups](ROADMAP.md).

## Recorded guitar harmonics (package 79; Lua/content only)

In **Synth > preset bank > Band / Recorded Harmonics**, choose **Recorded /
Natural Harmonics** or **Captured Rig / Pinch Harmonics**. Mixer saved-sound
selection offers the same sounds. These are dedicated opt-in sounds; imported
GM assignments and existing sound sets retain their current instruments.

Natural harmonics are keyed by sounding pitch, E3–B5 (MIDI 52–83), with a clean
chain. Pinch harmonics also use sounding-pitch keys, C4–C7 (60–96), through the
reviewed captured heavy rig. Original fretted notes and overtones stay in the
provenance; alternate takes are grouped by audible pitch. Keys
outside these ranges are silent; neither bank is a full-range ordinary guitar.
The bell-like/squealing attacks are recordings, not a blanket distortion boost.

On **New Song**, choose **Recorded harmonic accents** under **Band Sound Checks**,
then **Open sound check**. This opens an editable original four-bar band check.
Bars 1/2/3 expose the same pitched phrase as picked lead, natural harmonics and pinch
harmonics; bar 4 exchanges accents. Bass/kit stay constant. Each sound occupies
its own editable track and can use track, performer and master EQ/compression.

The two CC BY 4.0 Guitar-TECHS banks retain player/string/source identities,
actual alternate takes where available and exact conversion provenance. Weak,
misaligned and pitch-tracking artifacts are rejected. All nineteen existing
banks are unchanged. This adds harmonic colors; dedicated recorded connected
gestures and artist-target acceptance remain open within priority one.

The optional sample content must be installed alongside this Lua package.
Native API 36 remains sufficient; no C++ server rebuild is needed.

## Drummer hand and stick correction (package 78; Lua only)

The normal right-handed groove uses the right stick for hi-hat and the left for
snare. Fast rolls/fills can alternate; simultaneous outer cymbals reserve their
reachable hand and leave the other stick for the snare. MIDI/audio stays intact
when an overdub contains more than two simultaneous stick hits.

The credited stick mesh is turned about a measured grip near its butt, with its
rounded -Y tip aimed at the measured drum/cymbal contact. The kit's default wrist
anchors and palm frames follow that grip. Timpani calibration is unchanged.
This package needs a client reconnect; native API 36 remains sufficient.

## Member and song-master EQ/compression (package 77 / API 36)

- **Band > Mix** on a member row opens that performer's shared strip. Every
  routed track plus that output's delay/reverb returns feeds one EQ/compressor.
  The member Level/Mute controls act on the entire group. Individual track
  settings stay independent.
- **Mixer > Master Mix** opens the song master EQ/compressor and master fader.
  All project outputs, including this keyboard, use the same master settings.
  Compression links their detector envelopes while keeping the existing spatial
  emitters. Another player's independent song has its own master link.
- Both pages have bypass toggles, high-pass, bass/mid/treble EQ, threshold, ratio,
  attack, release, makeup and live peak/RMS/gain-reduction meters. Values support
  numeric entry and smooth dragging. Bus processing saves with the project and
  supports Undo/Redo, live network changes and late listeners. Old songs migrate
  with both strips bypassed. No recursive bus sends or bus automation are added.

Signal order: track inserts/faders/sends; output dry plus returns; member
EQ/compressor/level; song EQ/linked compressor/master fader; output limiter;
existing world attenuation/acoustics and local monitor volume.

The spatial master uses the energy sum of attack/release envelopes from the
independent output queues, published every 32 frames at 48 kHz. It is a linked
multi-output compressor, not a phase-coherent mono sum after world attenuation.
Master peak/RMS show the loudest output; GR shows the linked detector response.
Full stereo/group graph routing remains a later slice.

**Guitar navigation:** clicking Guitar on an existing recorded or synthesized
string sound opens its current controls. It preserves the source, selected
personal patch, edited amp/articulation values and sample references. Explicit
source changes remain separate actions.

This source/build is local-only. Loading it needs the matching API-36 client and
package-79 server Lua. No C++ server rebuild or public/VPS rollout is required.

## Captured heavy rig (package 76 / API 35; local only)

On **Mixer > Sound set**, choose **Band / Captured Heavy Rig**. Individual sounds
are **Captured Rig / Heavy**, **Captured Rig / Palm Mutes** and **Captured Rig /
Lead**, also grouped in Synth's **Band / Captured Rig** bank. **Synth > Effects >
Character > Captured high gain** exposes the native amp response directly.
Drive 12 dB is the reviewed input calibration; these presets keep Cabinet Off
because the capture already includes its cabinet. Use the normal output/fader
to change listening level independently of input saturation.

This is the third comparison's full captured rig, reviewed as much better than
the previous two passages, implemented directly in the client engine with fixed
weights and no plugin host. Two actual corrected bridge/neck DI takes per root
supply independent alternates. Original v1 bank files and presets retain their
identities. The MIT amp/model credits and CC BY 4.0 guitar credits are separate.
This is an improved heavy starting point, not an accepted album-tone recreation.
DOOM/reference refinement and remaining captured performance gestures stay open.


## Band sound candidates (package 75 / API 34; local only)

Mixer's sound-set picker adds **Band / ...** starting points for heavy rock,
modern/alternative metal, funk/slap, clean electric, blues/jazz and acoustic/
classical. **New Song → Band sound checks** supplies matching editable exercises,
including real slap/pop, low-B industrial and scooped-thrash comparisons. Existing
set and preset IDs remain available; saved personal sounds are not rewritten.
The **Band / Curated** preset bank exposes individual sounds. Channel EQ recipes
save with the project; switching away preserves subsequently customized EQ.

The funk set deliberately reinterprets GM finger bass as thumb slap. GM picked
bass stays picked; GM slap/pop programs select actual corresponding recordings.
**Strings → Articulation** (or saved note expression/CC mapping) selects recorded
short and muted-thump attacks. These six-root recordings have one recorded
dynamic per pitch; velocity scales it. They do not invent velocity layers or
alternate takes. Acoustic guitar candidates retain their recorded natural tails
with gentler gate releases; dedicated note-off release recordings are not added.

**Synth → Effects → Character → Staged amp** adds an oversampled cascaded
preamp with interstage bass filtering and bounded compression. Industrial uses
the existing parallel branch too. Adjacent Studio tracks start on different
real recorded alternates when a bank provides them, avoiding identical sampled
double-tracks. Single-performance banks cannot acquire real alternates this way.

Listening review accepted the non-heavy sets as decent starting points, but
**has not accepted the heavy presets as meeting the Master of Puppets/Rip & Tear
targets**. C remains the clearer thrash baseline; the industrial candidate is
an improvement that still needs work. These are candidates, not album emulations
or completion of priority one. The rejected separately processed FreePats amp
audition is not included in the installed library.

## Note-driven instrument presentation (package 74 / API 33)

Guitar/bass performers now read the native audio engine's attack-time string,
tuning, transpose and pick direction. Fretting hands travel by physical fret
spacing; assigned fingers curl/spread toward their strings, open strings lift
fretting fingers, and bass plucks alternate index/middle fingers. Picking and
strumming follow each instrument's own recent attacks. No MIDI pitch, timing,
velocity or sound changes are made by the presentation layer.

Use **Piano > Guitar / strum > Preview / Apply** to save explicit string/stroke
assignments and tuning. Unassigned notes receive a bounded visual Auto guess.
The current hands use joint curls/spread and arm IK, not full fingertip contact
IK; extreme stretches, some articulations and custom rigs still need refinement.

The full-kit drummer has separate stick-hit and foot-event histories. Kick and
pedal-hi-hat notes never create arm swings. Closed/open hat events set left-foot
pressure; kick attacks rock the right foot. Stick tips use measured inner-rim
contact points and recoil, with outer cymbals kept on their reachable hand side.
Impossible simultaneous hits compete for the two visible sticks; all audio notes
still play. Foot motion is presentation; the kit's pedal meshes remain static.

The kit is scaled/repositioned for the seated actor, with updated default grips
and pedal targets. Guitar wrists allow finger-length clearance; acoustic and
classical bodies get independent picking-hand clearance. Your Pose tuner values
remain authoritative: if a saved local override retains an old fit, reset that
instrument in the poser to adopt the new defaults, then refine/export as usual.

The read-only native snapshot uses fixed, once-allocated atomic storage. Its
reader runs on the Lua/control thread; the audio writer allocates and locks
nothing new. It includes short released attacks so fast drums remain visible
between frames. Stop, release/panic, close and expiry clear presentation state.
The API-33 client is required; server C++ and protocol 27 are unchanged.

## Independent unison strings and acoustic props (package 73 / API 32)

On Piano > Guitar / strum, Preview and Apply now save every chosen note's
low-to-high string number and pick direction, together with the matching track
tuning. Existing attack expression is retained. Source pitch and velocity stay
intact; deliberate strum offsets and same-string gate shortening work as before.
Apply freezes that track's program following so a later imported program change
cannot undo the chosen tuning. The change is one Undo; reapplying an identical
plan adds no history. Linked clips and private saves retain the assignments.

Two strings can now play the same pitch with independent native gates, held-key
return and sustain. A short note no longer waits for the other string's gate or
releases it. Ordinary live key-up releases matching live strings while score
ownership stays separate. Stop, loops, replacements and key indicators use the
same fixed ownership state. No new wire controls or note-sidecar format are used.
New Song > Band sound checks > **Twin-string sustain** demonstrates unequal gates
on saved unison string assignments. The bank is still mapped by pitch/velocity;
this does not claim distinct per-string recorded timbres.

**Acoustic guitar** and **Classical guitar** join the Band instrument picker,
Auto NPC routing, F9 inventory/ready choices and Pose tuner. New GM 25/24 guitar
parts choose the corresponding physical prop, independently of their sound.
Existing saved physical choices stay intact. Credited CC BY models have separate
NIFs/icons and canonical string/neck axes matching the guitar grip. Defaults
start from the guitar pose and each can be tuned independently. The F9 panel
adapts to its fourth instrument row without overlapping its bottom controls.

Native regression checks cover independent unison gates, sustain, live key-up,
loop/block independence and Stop. Converted NIF front/side/back renders and all
asset hashes pass; live actor hand fit and listening acceptance remain pending.
This local-only update requires the API-32 client but no C++ server rebuild.

## Reviewed bridge thrash starter (package 73 / API 32)

**Mixer > Sound set > Captured Band / Thrash** now uses the brighter original
Guitar-TECHS player 1 bridge DI, calibrated input gain, tightened pre-drive EQ and
an editable channel low-mid cut/treble shelf. **New Song > Band sound checks >
Bridge thrash / C** opens the exact original test phrase and backing. The guitar
stem matches the reviewed C render within one PCM16 quantization step.

The earlier neck-pickup B comparison was rejected as quieter/muddier. C was
approved as a clearer starting point after matching guitar loudness (0.02 LU
apart), with identical bass/drum backing. This is a starter acceptance, not a
claim that every genre or imported MIDI now sounds convincing.

The amp preset is **Captured Bridge Thrash**. Its channel EQ is separate from the
instrument preset, visible under Mixer > Mix. Preset/genre selection in Studio
installs that EQ while preserving compression and effect sends. Cycling away
removes the exact built-in EQ recipe; a subsequently customized EQ is preserved.
Undo and private project saves retain the entire sound. Old saved patch snapshots
and every older bank retain their identities until the player explicitly changes
sounds. Source gain is an optional sample-reference calibration (.25–8, default
unity), applied before the filter/amp; musical control IDs are unchanged.

All twelve installed banks total 272,066,488 decoded bytes if decoded together.
The library now exceeds the unchanged 256-MiB resident sample cache; banks load on
demand and unused, unpinned banks can be evicted. Each factory sound set's union
of possible references and every sound-check project fit below 252 MiB. A custom
project pinning too many different banks still gets the existing bounded-memory
error rather than an unbounded allocation. CC BY credits cover both DI sources.

## Recorded per-note attacks (package 72 / native API 30)

**Captured Band / Clean, Rock, Thrash and Funk** add opt-in sound sets with
new **Captured Humbucker** presets. These use original Guitar-TECHS player 2
neck-pickup DI open notes and pitched palm mutes, under CC BY 4.0. The dataset
creators, license, source links and conversion changes are in the optional
sample content's `licenses/guitar-techs-ATTRIBUTION.txt`. Existing sound sets
and saved patch snapshots remain unchanged.

A single patch can now contain optional recorded **open / short / dead** banks.
Choose **Sampled Expressive Finger Bass** for recorded regular/staccato/ghost
attacks. On Synth > Strings, **New-note articulation** chooses Patch, Open,
Palm/short or Dead/ghost. On Piano, select notes and use **Note expression** to
save each attack choice; the same existing MIDI CC/keyswitch mapping works live
and in takes. Open uses the base recording unless an explicit open bank exists.
The captured guitar presets have a Palm/short bank; Dead still uses modeled
choking. The expressive finger bass has captured short and ghost banks.

Captured variants bypass the extra mute/dead envelope, so the recording is not
muted twice. Each voice owns its selected immutable PCM cursor and round-robin
counter. Held legato retains its source; picked slides reselect on each attack.
Missing mappings keep the existing modeled behavior. An explicitly configured
but unavailable/mismatched file stays silent; readiness checks preload and
validate all references. All selections persist in private/shared projects,
personal sounds and network snapshots, with normal Undo and recorded expression.

Imported MIDI usually lacks picking/muting information. Captured Thrash uses a
muted rhythm starting patch; add Open expression to sustained accents as needed.
Changing a sound set does not invent missing performance instructions. The new
Guitar-TECHS adaptation has one actual recorded performance per sparse root,
no extra velocity layers/round robins. MIDI 35-39 transpose low E downward;
open tails cap at 3 seconds and palms at .7 seconds. No captured release,
hammer-on or slide transitions are claimed.

All ten banks reserve 262,831,288 decoded bytes, leaving 5,604,168 bytes inside
the unchanged 256-MiB shared PCM budget. References share existing buffers;
per-note switching does not concatenate or duplicate banks. The two guitar
files add 4,618,168 encoded bytes. Local API-30 client installation is required;
there is no server C++ change, public deployment or hosted-asset update here.

## Captured bass attacks (package 71 / native API 29)

Mixer's sound dropdown and Synth's **CC Sampled Instruments** bank now offer
**Sampled Short Finger Bass** and **Sampled Ghost Finger Bass**. These use actual
CC0 Karoryfer Darkblack staccato/ghost recordings, with two real alternate takes;
ghost attacks retain two recorded dynamic layers. Short attacks have one
recorded dynamic with ordinary MIDI velocity scaling. They are separate sounds,
so select them for a track or split a phrase between tracks. Palm/Dead expression
does not automatically switch between the new banks. No existing sound set or
saved sound is retuned or reassigned.

For a comparison, open **New Song > Band sound checks > Recorded bass attacks >
Open sound check**. Bars 1, 2 and 3 play the identical bass phrase using regular,
short and ghost recordings; bar 4 alternates them. Guitar and kit provide mix
context. The three bass sounds remain explicit when selecting another starting
set, which changes the backing instruments. Focus or Solo the bass tracks in
Mixer to inspect each recording. Ghost attacks are deliberately quieter than
normal plucks. Ordinary Save, Undo, Piano editing and MIDI export apply.

The two additional banks add about 7.4 MiB of content and 14.9 MiB of decoded
audio. All eight banks fit the existing 256-MiB shared limit, leaving about
14.2 MiB for other clips; large additional samples can still reach that budget.
Old banks/fingerprints remain intact. This is installed locally only and uses
the existing client; public users need a future matching content update.

These are finger-bass short/ghost attacks, not captured guitar palm mutes,
picked-bass staccato, slap/pop, slides or release-trigger playback. Those and
full-band listening acceptance remain priority-one work.

## Band sound checks (package 70 / native API 29)

Open **New Song**, then use **Band sound checks** below the blank-song settings.
Choose **Heavy rhythm**, **Tight thrash**, **Funk groove**, **Clean chords / lead**
or **Acoustic / classical**, select its starting sound set, and **Open sound check**.
The ordinary Save / Keep recovery / Cancel choice protects unsaved work. Each
check opens as a detached, unsaved project; Undo restores the previous document.
Existing named saves, personal sounds and physical band/leader/layout preferences
stay intact. Nothing starts playing or spawns automatically when opening it.

Use **Play song** or **Play clips** for the complete four-bar loop, switch sound
sets in Mixer, and use **Focus selected** to hear an individual part against the
band. Every part is editable on Piano, exports as MIDI, and saves normally. The
checks contain original notes rather than an external MIDI dependency. They
include bass in concert register, a five-part kit, deliberately varied velocities,
and saved open/palm/dead/down/up choices on melodic attacks. Clean strums are
staggered and acoustic parts use fingerpicked voicings. Authored returns start
dry to expose the instruments; world acoustics/distance are separate.

These are evaluation and composing starting points using the existing sounds,
not a newly captured library or a claim of artist-specific realism. Dedicated
recorded muted/release/slap/hammer-on/slide gestures and animation refinement
remain priority-one work. Current recorded guitar muting still processes regular
DI plucks; the original bass banks retain regular finger/pick layers without
release/ghost samples. Package 71 adds separate captured attack banks above.

Offline auditions use the real compiler/native renderer. Package 70 corrects the
renderer/exporter to include master volume, channel processing, sends/returns and
an optional independent audibility gate. The original exercises have patch-only,
authored-expression and amp-bypass variants, plus guitar/bass/drum stems. Compare
full-band pairs at matched RMS; normalization affects only review WAVs, never
presets, faders or saved projects. See scripts/procedural-synth-tests/BAND-AUDITIONS.md.

This local-only package keeps native API 29 and protocol 27; no new client/server
engine build or hosted sound/model assets are needed. Physical controller,
in-game spatial and listening acceptance remain separate checks.

## Track fader and send automation (package 69 / native API 29)

Start **Play song** or **Play clips**, then choose **Mixer > Write mix to Auto**.
Move track faders and choose **End Auto write**. Channel **Mix > Write sends**
records delay/reverb-send sliders through the same transaction. Hardware bindings
for **Mixer / track level**, **Mixer / delaySend** and **Mixer / reverbSend** also
record when **Write mapped CCs to Auto** is armed on the Knobs / faders page.
The physical input connection and mappings work as before.

On **Auto**, select **Track fader**, **Delay send** or **Reverb send** to edit the
saved curve. Continuous curves follow Auto's Linear/Step choice. A first captured
lane preserves its initial saved value at time zero before adding later moves.
Captures use the native playhead; mapped hardware removes event age and input
compensation once. End write, Undo/Redo and private project saves retain both the
curves and the edited mix. Buffered pre-arm CCs are excluded whichever page arms
capture. The existing per-lane/project/control-point budgets still apply.

Native playback interprets faders as absolute levels, with independent post-fader
sends and 10 ms smoothing. Mute/Solo is a separate gate, so a recorded fade cannot
unmute a track and a saved zero fader can still fade up. Curves follow their
physical performer, including late-listener seek and loop/replacement chase.
Stop/removing a curve restores the saved manual target. Changing a manual mix
target takes over its running lane until the next Stop/seek/loop/replacement;
dedicated touch/latch write modes and moving replay fader widgets remain follow-ups.

Master, shared return and channel EQ/compressor automation remain future work;
those controls still make live saved edits. Studio mix lanes are not translated
into standard MIDI controllers on export. Native control IDs 214-216 append to
existing IDs; protocol 27 and the current score size budgets are unchanged.
The updated local client needs API 29. No C++ server rebuild or new sound assets
are required, and this slice is installed only on the usual local fixture.

## Physical knobs and faders (package 68 / native API 28)

Open **Piano > Record keyboard / Keyboard setup > Recording setup > MIDI mappings >
Knobs / faders**. Connect your Axiom from the recording/input setup as before.
Turn **Mappings: On**, choose **Add binding**, select a target and click **Learn CC**.
Move the physical knob or fader once to assign its controller number. Bindings
work while the Synth, Piano, Drums and other Studio pages are open.

Up to 16 local absolute 7-bit CC bindings can control synth parameters (including
volume, cutoff and drive), track levels, channel EQ/compression/sends, master
volume and delay/reverb returns. **Current track / Synth** follows the selected
Studio part or the sound currently open in Synth, including the manual instrument.
A fixed track number lets several physical faders mix different parts at once;
these are numbered slots, so review assignments after reordering/deleting tracks.
Missing fixed tracks are ignored. Master/return bindings apply to the whole song.

**Pickup: On** waits until the knob reaches or crosses the current saved value.
Selection, preset/document changes, external value edits, Hide/disconnect and
Reset controllers rearm pickup. Turn it off for immediate jumps. Continuous
controls span their native range; frequency/envelope controls use logarithmic
travel and discrete controls use valid even bins. CC 64 remains sustain; channel
mode CCs 120–127 cannot be assigned. All bindings share the input-channel filter
and cannot reuse the articulation/string/pick CCs. Relative encoders, 14-bit CC,
per-device profiles and custom subranges remain future work.

During native song/clips playback, **Write synth CCs to Auto** captures mapped
synth-parameter movements with input-age/latency compensation, alongside existing
articulation mappings, as one Undo transaction. Continuous targets use the current
Auto linear/step choice; discrete targets stay stepped. Knob movements also edit
the saved sound. Mixer/return faders are live saved edits; they do not yet have
score automation lanes. Keyboard takes retain notes and attack expression; use
explicit Auto write for continuous curves. Mapping configuration stays locked
during a keyboard take or Auto write.

Bindings stay in local player preferences; musical values and curves use the
existing private project/preset and authenticated multiplayer paths. UI value
fields/fills update in place. Busy MIDI polls keep CC/note order and make one
checkpoint per poll. This Lua-only slice keeps native API 28 and protocol 27;
only the usual local fixture is installed. Physical Axiom/listening acceptance
is still pending.

## Recorded note expression (package 67 / native API 28)

Mapped articulation, string selection and pick direction now save with each
recorded note. Use the physical controller/keyswitch mappings during a normal
keyboard take, then **Keep**. Two notes snapped to the same time can retain
different attacks. Their order follows the original attacks rather than key
release order. Notes and expression share the take's Undo/Cancel/recovery path.
Unmapped fields continue to follow the track's patch/automation.

This also works when recording into a reusable clip source. Capture into clips,
linked repeats, placement transpose/offset, source copies and note copy/paste
retain the expression. The existing string tuning/playability rules still apply
after transposition. The selected note's Piano caption shows its saved choices.
Use **Piano → Note expression** to assign articulation, string or pick direction
to selected notes, or **Use track sound / clear note overrides** to let the patch
and track automation control them again. Expression-only edits support Undo.

Saved note overrides take priority over the same track-level attack controls.
**Write mappings to Auto** remains useful for track-level gestures, while normal
recording now captures individual attack choices directly. Same-pitch unisons on
separate strings remain outside the current pitch-owned gate model. Ordinary
MIDI export writes the musical notes; Studio-specific expression stays in the
project, not in portable GM MIDI.

Old notes retain their original timing/velocity encoding. Edited/source notes
use an optional bounded one-byte-per-note expression sidecar; legacy piano notes
use a validated optional expression table. Native scores attach one validated
companion record to each expressive attack. These do not consume the 60,000-note
or note-rate allowance, but share the existing 68,192-record transfer budget with
notes/automation. Excessive expanded expressive arrangements fail clearly rather
than dropping notes. Existing document/clip/voice limits remain in force.

This candidate is installed only in the usual local port-25567 fixture and needs
the matching API-28 client. No VPS/public deployment or new asset package.

## MIDI articulation mapping (package 66 / native API 27)

Open **Piano → Keyboard / setup → Recording setup → MIDI mappings**. Connect
your controller in Recording setup first. Bindings are local player preferences
and default to disabled. Enable **Mappings**, then enter a CC number or press
**Learn CC** and move the desired controller. **-1** turns a binding off. CC 64
remains sustain; channel-mode CCs and duplicate bindings are rejected.

Three destinations are available. Articulation divides CC values into four
equal ranges: **Patch / Open / Palm / Dead**. String selection divides them into
**Auto / strings 1–7**, counting lowest to highest. Pick direction divides them
into **Down / Up / Alternate**. String selection needs a per-string tuning and
Connect enabled on the sound's Strings page. Legato keeps its previous picked
articulation until a fresh attack; **Picked slides** reattacks on connections.

Optional keyswitches consume four consecutive MIDI notes, including releases:
the base key selects Patch, followed by Open, Palm and Dead. The default base is
MIDI 24 / C1; change it to avoid the register you play. No musical notes are
reserved until both Mappings and Keyswitches are enabled. The normal input
channel filter also applies to mappings. Saved bindings apply to the active input
device and target; expression is shared across accepted MIDI channels, not MPE.

Live changes affect subsequent attacks without editing the patch or document.
Native Synth/Studio queues carry immutable attack snapshots, so differently
mapped notes in one MIDI poll batch keep their own settings. Authenticated live
events carry the same three bounded values to the routed performer/listeners.
Hide, disconnect, target changes and controller reset clear transient overrides;
saved bindings remain. Sustained notes keep their normal release ownership.

To save gestures, play the song or clips and press **Write mappings to Auto**.
Move controllers/use keyswitches, then **End Auto write**. Stepped track curves
use the native audible position, event age and input compensation, save with the
project, and commit as one Undo. Disconnect ends this write transaction. Like
other Auto writes, playback updates use the existing scheduled score replacement.
These are track-level curves. Package 67 also saves distinct attack expression
with individual recorded notes and reusable sources, as described above; a second
Auto write pass is optional for those attacks. General CC assignments for volume,
filter, drive and other synth/mixer controls remain planned.

This is a local-only candidate using native synth API 27; network protocol stays
27 and no new sound assets are needed. Actual controller listening acceptance is
separate from the deterministic MIDI/native/UI tests.

## Independent guitar/bass strings (package 65 / native API 26)

Open **Mixer → Sound → Strings** (or the standalone Synth's **Strings** page).
Choose **Connect: Legato** or **Picked slides**, then set **Voices / tuning**:
**Guitar E**, **Drop D**, **Drop C**, **7-string B**, **Bass E**, or **5-string B**.
**Single voice** retains the previous mono behavior. **Poly / off** keeps ordinary
polyphonic playback regardless of the tuning; existing patches keep that default.

**String: Auto** prefers an available playable string with the lowest fret. When
all playable strings are held it connects to the closest held pitch on one of
them. This is a deterministic allocator, not an inferred guitar transcription.
For deliberate hammer-on/slide passages, select **String 1–7**, counting from
lowest to highest, or author **Auto → String selection** as stepped automation.
Overlap notes assigned to the same string to connect them. Other strings keep
their notes, source cursors and envelopes; releasing a connected note returns to
the newest held note on that string alone. Selector changes apply to new attacks;
key-off still uses the note's original string. Separate phrases attack normally.

Legato preserves the picked source and velocity; Picked slides reattacks it.
Slide time uses the existing finite pitch transition. Each tuning allows 24 frets
and tests the incoming MIDI pitch before patch transposition. Unplayable pitches
or nonexistent selected strings use ordinary polyphonic gates without dropping
or transposing notes. The existing voice budget still applies. Tuning changes end
owned connected gestures and clear their held keys. Stop, panic, track release,
source changes and seek retain their cleanup behavior.

Generated melodic voices and gated recorded banks share this path. Drums,
one-shots and unzoned sample clips bypass it. Settings save with patches/projects,
Undo and replicated sound snapshots; tuning/selection use stepped Auto slots
212/213, preserving previous control IDs and values. Earlier held notes are still
not reconstructed on seek or late join. Same-pitch unisons on separate strings,
per-note stored fingering, new recorded gestures and finger animation remain
future work. MIDI export preserves notes, not these custom Studio sound controls.

This slice is installed only in the local port-25567 fixture. It needs its updated
API-26 client; it has not been published or deployed to the VPS servers.

## Composer movement (package 64)

Set **Leader plays: Off**, start the band, then use **Hide [F8]** to walk around
the performance. A composer can cross exterior-cell boundaries while the keyboard
remains in their loaded stage area. A short 2,000-unit transition allowance covers
cell changes arriving before the refreshed loaded-cell list. Heartbeats, score,
NPC formation and local Studio project remain intact; observers can also cross
outdoor seams while listening. The stage stays where it was placed.

Finish, disconnect, an expired lease, a removed keyboard, moving into a different
interior or leaving the loaded stage area still ends the session. Picking up or
acquiring the keyboard remains proximity-limited; Leader plays: On keeps its
instrument-range rules. Session cleanup reasons log under `[SynthSession]`.
This fixes unconditional client/server cleanup on any cell change, separately
from package 63's performer-placement correction. It is Lua-only.

## Exterior cell boundaries (package 63)

NPC formation slots may span adjacent exterior cells. Each spawn/teleport and
completion check uses the canonical exterior cell for that slot's coordinates.
An owned performer remains Ready across a nearby exterior boundary, within the
existing 2,000-unit workstation range, and remains a loaded visual/audio source.
Different interiors remain isolated; ownership and player consent are unchanged.
Restaging reuses existing performers and updates their saved cell locations.

This fixes an outdoor setup timeout where a correctly grounded NPC migrated to
the next cell immediately after spawning, but setup still waited in the leader's
cell. Stage failures now log as `[SynthStage]` on the client/server for diagnosis.
This is a Lua-only update using the same client executable and asset bundle.

## Outdoor band staging (package 62)

Auto NPC band / Restage grid follow each performer's measured ground height on
slopes up to 35 degrees, including ascending/descending and gently rolling ground.
The floor check allows height to vary with the surface normal instead of demanding
an almost-flat footprint. The server bounds each floor hint by its grid slot's
distance from the leader, with an absolute 512-unit rise/drop cap. Missing ground,
abrupt ledges, steep faces, walls and blocked headroom still reject placement.
An uphill retry reaches floors above the initial cast without exceeding eight
collision rays per frame; ordinary indoor casts start low to avoid selecting roofs.

Actors, stools and instruments remain upright; this does not add foot IK or tilt
furniture to terrain. A Lua package/server-script reload is sufficient; native
API 25, protocol 27 and the existing asset bundle are unchanged.

## Extending a source and its final note (package 61)

Dragging a placement's right edge in Arrange clips repeats/trims its source;
it does not change the source's note-editing boundary. Open **Edit source**, then
in Piano use **Use placement length** to match that selected placement, or choose
a larger **Source length** in quarter notes. Then drag the last note's right
edge to lengthen its gate. This changes the shared source for all linked
placements; use **Make unique** first if only one placement should change.

The source retains its 64-quarter-note limit (16 bars in 4/4). Matching includes
any source offset. Length changes preserve existing note bytes and support Undo;
shrinking through a saved note is rejected without trimming it. Playback still
clips held gates at placement/song boundaries; release-envelope tails are separate.

Piano selection and drag previews no longer refresh/reattach the background grid
above cached note images. Scrolling refreshes the grid first and repaints visible
notes afterward, so continuous notes remain visually solid.

## Piano recording and arrangement workspace (package 60)

On **Piano**, click **Record**, play after the count-in, then **Keep** or **Cancel**.
Amber notes preview the uncommitted take, including held gates. The editor follows
recording time/pitch; saved notes and history change only on Keep. Switching
between the recording keyboard, setup and Piano no longer finishes a take.

**Record until Keep** defaults on in Recording / Recording setup. A stopped song
take can outlast the current song; Keep grows it to complete bars in the same
Undo action. Cancel leaves length and notes untouched. Authored songs retain
their 256-bar limit, legacy piano patterns 16 bars, native clocks 30 minutes
including count-in, and existing note-capacity limits still apply. Shared clip
sources keep their fixed source length; live overdubs keep the playback/loop
boundary. Automatic ends explain the relevant limit and preserve the take.

**Record click** defaults on independently of **Playback click** and
**Count-in click**. The count-in tone and level are unchanged. Change click
toggles/volume during a take without resetting its clock or releasing MIDI notes.
**Test click** in Recording setup plays a short local test. Timing/input changes
still require Keep/Cancel; these preferences stay with the local player profile.

The clip arranger can scroll beyond existing material (up to bar 256 for authored
songs), without changing song length until you place material. Use the scrollbar,
wheel or time buttons; Ctrl-wheel / Zoom buttons change the visible bar count.
**Expand** fills the window with the arrangement editor; Escape restores it.
Piano and arrangement playheads appear on the first start and update each frame,
after any UI redraw, independently of slower meter/text updates. Playback reveals
the starting position once and preserves subsequent manual scrolling.

This is a Lua package update; native API 25 and the client executable are unchanged.

## Shared clip-loop range and Fit clips (package 59)

**Play clips** uses one shared pattern range for piano, edited MIDI, placed clips
and drum lanes. The header's **Clips N** selector controls that range; the Drums
page uses the same setting. A captured recording can be longer than this range:
the notes stay saved, but only its beginning plays until the loop is expanded.
A long first gate can then sound continuously as that short range repeats.

On **Piano**, click **Fit clips**, or choose **Fit clips** from the header's
**Clips N** dropdown. It fits the shared range to all authored/converted notes,
placed clip ends and later saved drum steps, rounded to the next pattern bar.
The limit remains 16 four-quarter pattern bars. Over-limit arrangements get a
**Play song** suggestion instead of being clamped. Unedited imported MIDIs and
unplaced clip-library entries are not included in fitting.

Fit stops current playback when the range changes; press Play clips again.
The range change is one Undo step and never trims the original notes, gates,
placements or hidden later drum data. Active/failed recording takes are protected.
If a manually shortened range excludes authored material, playback now reports
that explicitly and points to Fit clips or Play song.

**Play song** follows the full arrangement and song timing map. While editing a
reusable clip source, the playback button says **Play source** and uses that
source's own length independently of the shared pattern range. Song length and
saved clip-source lengths are not changed by Fit clips. Native API stays 25;
this Lua/UI update needs a package reload, not a new client executable.

## Connected mono slides and legato (package 58 / native API 25)

Open **Mixer → a track's Sound → Strings**, or **Strings** in the standalone
Synth editor. **Connect** selects **Poly / off**, **Mono legato**, or **Mono
picked**. **Slide time** uses seconds; 0.08 (80 ms) is a starting point.
Three explicit presets are available: **Legato Electric Lead**, **Legato Finger
Bass**, and **Legato Sampled Lead** (the last needs the existing electric DI bank).
Ordinary sound sets stay polyphonic. These mono modes are intended for a single
melodic line, not an entire polyphonic guitar arrangement.

Hold one key and press another before releasing it, or overlap successive note
gates in Piano. Overlapping active gates connect; separate phrases attack at
their target pitch normally. **Mono legato** keeps the same source cursor/string
resonator, envelopes, picked velocity and latched pick/articulation while pitch
slides to the new note. **Mono picked** reattacks the source with the new velocity
while sliding. Repeated same-pitch note-ons reattack normally. Zero slide time
changes pitch immediately without the legato reattack; duration latches at each
connection and reaches the exact target in finite time, including mid-slide
retargets. Changing the time control does not retime an already running slide.

The most recently held key has priority. Releasing it returns to the newest
remaining held key; releasing an older key cannot cut the current note. Sustain-
retained gates can also connect. Stop, panic, track release, sample-source change and
seek clear the appropriate transient held-note state. Enabling mono fades other
held voices; switching back to Poly permits new chords without recreating earlier
suppressed notes. A source-type change starts a fresh attack on its next note.

Generated melodic sources and gated multisample banks use the native path.
One-shot percussion and ordinary unzoned voice/effect clips bypass it. Recorded
legato retunes the previous recording; it does not supply captured slide/hammer-on
transitions, new release samples or infinite sustain loops. A source that naturally
ends or is muted to silence needs another picked attack. Package 65 adds independent
strings as described above; detailed finger animation and recorded gestures remain
future work. Use Poly or Picked slides when a new pick/articulation must take effect.

Connect and Slide time save with sounds/projects, replicate to band listeners and
are available under **Auto → String connect mode / Slide time**. Auto uses seconds
for slide time (0.08 = 80 ms). Modes use stepped slot 210; time uses slot 211.
Existing control IDs remain stable; old saves default to Poly / off. Normal MIDI
exports retain overlapping notes but do not encode these custom Studio FX/mode
settings as GM events. This native slice requires the updated API-25 client.
Seek/late-join playback retains the existing future-attack behavior: earlier
held voices and their connected source history are not reconstructed. That
remains part of the multiplayer timing work.

## Guitar/bass fingering and strum authoring (package 57)

Open **Piano → Guitar / bass tools** on an editable melodic part or shared clip
source. An imported unedited part needs **Edit MIDI first**. Choose a standard,
Drop D, Drop C, seven-string, four-string bass or five-string bass tuning; set
the allowed fret range/span, pick spacing and Down/Up/Alternate stroke direction.
The planner preserves written pitches and velocities, accounting for the sound's
static **Tune** offset when choosing strings/frets. It does not load a different
sound, change the held instrument or infer missing chord notes/octaves.

**Preview plan** displays the string/fret assignments and actual pick delays.
String 1 is the highest string; tuning labels list open strings from low to high.
Down runs low to high, Up reverses it, and Alternate flips once per edited
gesture. Equal-onset notes form a gesture; naturally staggered imported notes are
not automatically regrouped. Open strings do not count toward the fretted span.
The bounded, deterministic search prefers low positions, smaller movement and
free strings. It makes local choices; it is not an exhaustive whole-song solver.

**Apply / one Undo** writes ordinary note starts/gates. Later picks keep their
original note-off positions. Reusing a string can shorten its previous selected
gate; the instrument's release envelope still applies. All pitches/velocities
remain unchanged. All-notes scope edits the active source; Selected-notes scope
protects every other note, while analyzing the whole source for context. Use a
separate clip for a smaller phrase if other notes cannot fit the chosen tuning.
Unplayable/oversized chords, duplicate simultaneous unisons, delays that erase a
note or cross the next attack, and exhausted search budgets reject the complete
plan instead of dropping notes. Reduce spacing/fret range, widen the span or split
the source as appropriate. Empty selection never means All notes.

Pick spacing is milliseconds per physical string at the source tempo. Full-song
edits follow tempo changes; pattern/clip sources use project BPM, and linked
placements then scale musically with their playback tempo. The source's existing
tick resolution quantizes the actual delay shown in the preview. Settings/source/
selection changes invalidate the plan. Recording and uncommitted failed takes are
protected; disable program following or Tune automation before fixed-tuning
analysis. Fractional coarse Tune offsets are unsupported by the fingering tool.

Apply is one undoable note edit, supports normal native bar-boundary replacement,
and survives project save/load, source-free playback, linked placements and MIDI
export. Preview and tool options are transient; the resulting notes are saved.
Escape returns to Piano. This is an explicit composition tool, not live hardware
strum input, persistent per-string voice ownership, fret/finger animation, or
connected legato/hammer-on/slide synthesis. Those remain later work. Native API
24 is unchanged; no client rebuild or new assets are required for this Lua slice.

## Experimental parallel processing (package 56 / native API 24)

Open **Mixer → a track's Sound → Parallel**, or **Parallel** on the standalone
Synth page. **Browse → Experimental / Industrial** contains **Industrial Parallel
Chug**, **Industrial Parallel Saw**, and **Industrial Parallel Bass**. These are
opt-in starting points; ordinary Rock/Metal/Thrash sets are unchanged.

Flow: source → pre-drive cut / amp EQ → two paths (normal amp drive, and parallel
clean + dirty + following noise) → blend paths → shared DC removal / drive tone /
cabinet → post-cab cuts → effects output → channel/mixer/room processing. The
parallel path has its own Dirty drive. Clean means undistorted before the shared
cabinet/tone, not a cabinet bypass.

- **Parallel blend:** zero retains the exact previous path; one selects the new
  branch. **Clean layer**, **Dirty layer**, and **Following noise** sum with weights
  normalized when their sum exceeds one. Zero all three to silence the branch.
  Noise follows source amplitude and cannot start by itself.
- **Dirty shape / drive:** soft clipping, hard clipping, wavefolding and full-wave
  rectification at 4× sample rate with filtered resampling. Downstream DC removal
  handles rectification. Oversampling reduces aliasing; extreme folding can still
  alias. This is not a new guitar recording or a recreation of an album tone.
- **Comb amount / delay / feedback:** a damped mono fractional-delay comb with
  0.5–20 ms delay and feedback bounded to ±0.85. **Comb rate / depth** modulate the
  delay. Feedback normalization limits buildup. This colors sound; it does not
  replace room reflections or provide stereo widening.
- **Quiet-signal lift:** up to 18 dB of upward compression below a fixed −30 dB
  nominal input level (the synth's 0.18 pre-volume calibration), with gain
  smoothing and a near-silence gate. Channel compression remains under
  **Mixer → Mix**. Multiband dynamics are not part of this insert.

The controls work on generated and sampled sources. Comb/release tails briefly
continue after note-off. Disabling the branch fades it out and clears histories.
Histories belong to each instrument, including routed NPC/player outputs; buffers
are allocated once on the control thread and reused. Both paths have matching
16-frame resampling latency before the cabinet.

All twelve controls save with sounds/projects and are available under **Auto**.
Shape is stepped: 0 Soft, 1 Hard, 2 Fold, 3 Rectify; other controls interpolate.
Wire slots 198–209 preserve existing MIDI/string IDs. Old projects receive blend=0.
Custom curves stay in Studio projects, not standard GM events in exported MIDI.
No new content download or external plugin is required. Full-band listening
acceptance remains separate.

## Pick behavior and articulation (package 55 / native API 23)

Open **Mixer → a track's Sound → Strings** (or **Strings** in the standalone
synth editor). The neighboring **Effects** page contains the captured cabinet
and pre-drive/post-cabinet cuts from package 54.

**Strings** offers:

- **New-note articulation:** 0 Patch retains the existing live mute controls;
  1 Open bypasses modeled muting; 2 Palm mute applies a damped/filtered envelope;
  3 Dead/choked produces a short new note that finishes without waiting for
  note-off. These modes latch at each strike; already-held notes keep their mode.
- **Pick attack/decay:** velocity-sensitive, band-limited modeled pick excitation.
- **Pick pitch:** a short attack pitch movement that settles in about 12 ms per
  decay time constant. Zero preserves the written pitch throughout the attack.
- **Pick direction:** Down, Up or Alternate; **Modeled pick variation** makes
  small repeatable differences in attack/level and generated-string excitation.
  These controls do not move note starts or gates.
- **String resonance:** a live, smoothed amount for two evolving harmonic
  resonators. This affects already-held notes and supports continuous automation.
  Generated strings retain the existing resonating delay-line source and pick
  position control. Recorded DI retains its actual note/velocity/alternate zones.

Use **Auto → String articulation** in the parameter selector to author phrases. Add
stepped values 1, 2 or 3 at the desired note starts; interpolation is disabled
for articulation/direction. Pick controls are also available in that selector.
The new controls use wire slots 191–197; existing MIDI controls retain their IDs.
Custom expression curves are Studio project data, not standard GM articulation
events in an exported MIDI file. Ordinary MIDI imports do not infer gestures.

Reapply the recorded or generated guitar/bass presets/sound sets for updated
starting points. Existing saved sounds load with neutral new defaults. This is
modeled expression, not new muted/upstroke/fret/release recordings or a complete
six-string performance model. One-shot percussion and ordinary voice/effect clips
bypass it. The controls work on generated melodic sources and gated sample banks;
the Strings page is hidden for unsupported sample clips and drums.

## Captured cabinets and full-band audition (package 54 / native API 22)

In a track's **Sound → Effects** page, **Speaker** now includes three captured
cabinet/microphone responses: **IR V30 / SM57**, **IR DV77 / SM57** and
**IR Rockdriver / e606**. These CC0 captures by Jester Dyne / Bastian Karschewski
use native partitioned convolution after drive. Choices 0–3 retain the original
filters. Old projects keep their saved choices. New pre-drive low-cut and
post-cabinet low/high-cut controls default to zero/bypass for old sounds.
Use **Mixer → Mix** for independently saved post-cabinet channel EQ/compression.

Reapply a recorded Rock, Metal or Thrash sound set to use the new cabinet defaults.
The generated-string voice and recorded DI both use this same effects stage;
this slice does not replace the string model or add new articulation recordings.
IR processing adds 64 frames (1.33 ms) to the existing insert latency, with
crossfaded cabinet changes and no audio-thread allocation or loading.

On **Mixer**, select a track and press **Focus selected (local)**. Other tracks
in that Studio performance are dimmed to 25% (about −12 dB), retaining drums/bass
for tone decisions. Selecting another row moves focus. **Full mix (end focus)**
restores normal monitoring. This does not change saved faders, mute/solo, project
history or other players' playback. Existing mute/solo still applies. Focus
resets when loading/importing a document or changing track identities; it remains
available while opening the selected track's Sound editor.

Capture provenance, source WAVs, license handbook and deterministic preparation
metadata are in `files/server/optional-assets/fetcher.studio-cabinet-irs/`.

## Dense MIDI songs and recorded-band balance (package 53 / native API 21)

Preloaded scores now allow **256 note starts/sec with a 512-note burst** across
the song. Client compilation, server validation and native playback agree,
including the loop boundary. The separate live-note network allowance stays at
40/sec, burst 80. The 32-part, 60,000-note, 30-minute and overlap budgets remain.
Matching native clients are required; an older API reports that requirement.

Recorded acoustic drums have higher output, and the recorded rock/metal guitars
have lower levels, distinct amp EQ/tone and shorter releases. Choose a sound set
again to apply these starting points to an existing project; saved sound snapshots
and manual mixer faders are preserved until you choose to replace the sounds.

Try **Mixer → Sound set → Recorded Band / Thrash** for heavy MIDI arrangements.
It deliberately reinterprets GM clean electric rhythm guitars as distorted,
tight-gated rhythm parts, retains acoustic guitars, and gives named Solo/Lead
overdrive/distortion parts a separate recorded lead preset. Other recorded sets
continue to honor GM clean guitars. The existing clean DI bank, alternate takes
and modeled damping are used; these are starting sounds, not artist-matched
recordings. Dedicated palm-muted samples, richer articulations and cabinet IRs
remain future sound work.

## Non-playing band leader (package 52)

On **Band**, turn **Leader plays: Off** before creating the automatic NPC band.
The leader no longer receives the placed keyboard's playing pose and can walk
around within the same cell while the band continues. Use **Hide [F8]** to close
the editor while retaining playback; **Finish** ends the session. The setting is
synchronized to other players and late listeners. Explicit player-performer
assignments still play their assigned instrument. Return within reach to pick up
the keyboard. Leaving the cell or disconnecting still ends the session.

## Electric guitar, bass and full drum-kit models (package 51)

Band's instrument picker offers **guitar**, **bass** and **drumkit**, alongside
the original lute, hand drum and orchestra instruments. Newly imported guitar,
bass and GM percussion parts default to those physical choices. Sound selection
remains independent. Older saved arrangements retain their chosen models; use
**Band → Match GM models → Auto NPC band** to adopt the current defaults.
Matching is one undoable project edit and preserves notes, patches and mixing.

All compatible drum-kit lanes/parts share one physical drummer. Its kit is
anchored on the floor, with a compact stool, two sticks and an offset music stand.
Automatic staging reserves a wider formation (280-unit slot spacing, 300-unit
rows) and checks a larger floor footprint when a kit is present. Kit performers
use the seated presentation even in an otherwise standing layout. Players can
carry **Studio Guitar**, **Studio Bass** or **Studio Drum Kit** and select the
corresponding Ready button in the F9 performer panel.

Pose tuner has independent **guitar**, **bass** and **drumkit** entries. The kit
includes pelvis/legs/feet and stool position/rotation/scale controls. The initial
hand targets and note-sensitive stick motions are starting points for live
calibration. Detailed pedal motion, per-piece stick contact and accepted live
poses remain follow-up work. Meshes were inspected from front/side/back without
opening the client; this does not replace an in-game character check.

Sources: Kaif.3D's Les Paul-style guitar, JoY_3d's four-string bass and art.katja's
drum kit. All are CC BY 4.0, with source URLs, authors, changes and download hashes
in the optional content's `sketchfab-models.json` and `ATTRIBUTION.txt`. The kit's
display plinth/loose spare cymbal are omitted and dense hardware is simplified.
The bass/guitar retain their imported geometry. Converted content remains local
until a matching public content bundle is published.

## First recorded instrument bank

Package 48 adds **Sampled Electric Clean**, **Sampled Electric Crunch** and
**Sampled Electric Metal** under **CC Sampled Instruments** (also in Guitar).
Choose one from a track's saved-sound dropdown, or load it in Synth. All three
use recorded FreePats electric guitar through different native amp/cabinet
settings. Existing sounds and saved projects are not converted automatically.
The current catalog contains 87 presets.

Install the optional `fetcher.studio-samples` content folder as a data directory,
or merge its `sound` directory into existing test content. Its 34-MB v1 bank has
60 zones covering MIDI notes 35-86, the source's velocity groups and two actual
recorded alternates per group. Each note has its own source cursor/root tuning.
Samples are trimmed/aligned, mono 48 kHz PCM16 and capped at six seconds; the
original archive is retained separately. This does not add palm-mute, slide or
legato recordings, or sampled bass/drum/acoustic banks yet.

One immutable decoded bank (about 65 MiB) is shared between performers on each
client. Worker-thread loading, a shared 256-MiB PCM cache budget, bounded binary
validation and per-client file fingerprints keep loading outside the callback.
The server stores/relays the existing compact sample reference, not PCM; each
listener needs the matching installed content. Missing/mismatched banks stay
silent with sample status reporting. Source/license/conversion details are in
the optional asset folder's README, licenses and bank manifest.

MIDI program following is disabled when a recorded preset is chosen, so it
cannot replace that selection. Authored tracks using these built-ins export
their corresponding GM programs; original imported program metadata retains
precedence. The recording bank stays in the Studio project, not the MIDI file.
Use Sound for tuning/envelope/filter/amp edits; unused oscillator controls are
replaced by a recorded-source panel. Bank zones cannot be trimmed as though
they were one voice-line excerpt.

## Recorded articulation controls (package 50 / native API 20)

Select a recorded guitar/bass sound, then open Synth (or Mixer → Sound).
The recorded-source panel exposes **Palm mute (modeled)**, **Muted decay** and
**Muted tone**. Mute darkens the signal before the amplifier and progressively
damps each held note. Higher tone values darken it; shorter decay values tighten
it. Zero mute preserves the original recorded playback exactly. Damping removes
energy from a note; lowering mute again lets subsequent notes ring, while an
already damped note stays quiet until retriggered. **AMP R** sets the release
after a MIDI key/note is released. Short releases choke notes quickly; long
releases let them overlap. Sustain pedal behavior remains independent.

The new presets are **Sampled Tight Metal Rhythm**, **Sampled Muted Rock Rhythm**,
**Sampled Muted Funk Guitar** and **Sampled Electric Lead**. Mixer also offers
**Recorded Band / Funk**. Recorded sets map GM program 28 (muted electric) to
their muted preset; they preserve source program identity and do not guess
muting from track names or note length. Existing project snapshots retain their
settings. Switching from MIDI program-following to a recorded sound set disables
program-following as one undoable edit, preserving a valid saved project.

On Auto, select **Palm mute**, **Muted / string decay** or **Muted / string tone**
to draw/write changes in time. These use the existing parameter lanes and remain
part of the Studio project, alongside its patches and sample references. Ordinary
voice/effect samples and recorded drum one-shots retain their current playback.
These controls model damping of the current recordings. Dedicated palm-muted,
release, slide and slap/pop recordings remain future work.

## Recorded instruments (package 49 / native API 19)

The optional `fetcher.studio-samples` content now includes electric DI,
finger/picked bass, classical nylon, acoustic steel and an acoustic drum kit,
all adapted from CC0 recordings. Choose **Recorded Band / Clean**, **Recorded
Band / Rock** or **Recorded Band / Metal** in Mixer's Sound set dropdown, or
select a **Sampled** preset from **CC Sampled Instruments**. Drums → Kit →
**Recorded Acoustic**, then **+ Kit**, adds ten lanes. Existing sound sets and
saved patches retain their sounds. Unsupported sampled techniques/percussion
keep synthesized fallbacks in recorded sound sets.

Recorded hats choke across kit lanes within the same output. One-shot drum
tails overlap independently of MIDI note length; melodic samples use note gates.
Bank drum assignments retain their GM pitch rather than using reference root 60.
Sources, licenses, memory figures, key ranges and adaptation limits are in
`files/server/optional-assets/fetcher.studio-samples/README.md`. These local banks
must be included in a matching content release before public testers have them.

## Guitar, bass and full-kit sound foundations

Package 44 adds Classical Nylon, Acoustic Steel, Classic Heavy Rhythm, Tight
Thrash Rhythm, Percussive Metal Rhythm and Clean Funk Chops, plus acoustic,
fingered, picked, slap and pop bass starting patches. The catalog has 84 presets.
The Sound set picker adds Classic Heavy Rock, Thrash Metal, Alternative Metal,
Funk and Acoustic / Classical. Existing saved patch snapshots stay intact.

Imported GM nylon/steel/clean/muted/distorted guitars and bass playing styles
receive distinct assignments. The original program identity now persists through
conversion to editable notes, source-free Save/Load, sound-set changes and MIDI
export. Bass assignments preserve the written MIDI octave. Percussion maps rim,
clap, pedal hat, toms, ride/bell, crash/splash/china, tambourine and cowbell to
their own starting sounds. Other percussion has an explicit fallback.

On **Drums**, use **Kit** to choose **Full Acoustic**, **Full Metal** or **Full
Funk**, then **+ Kit**. Each adds ten lanes: kick, snare, closed/open/pedal hat,
three toms, ride and crash. Addition is one Undo step and needs ten free tracks.
The original four-lane kits remain available. Song's percussion-part picker
also exposes the added kit roles. Auto NPC band groups compatible kit parts
under one drummer while retaining independent lane sounds and mixing.

These are synthesized starting sounds using the existing native engine. More
realistic guitar/bass articulation, acoustic multisamples, cross-lane hi-hat
choking and dedicated guitar/bass/drum-set meshes and animations remain in the
first-priority roadmap. Presentation currently uses the existing lute and hand
drum models. No native API or protocol change is needed for this package;
the matching server Lua schema/project/layout modules are required.

## Seated NPC staging and model credits

On **Band**, choose **Layout: Seated**, then **Auto NPC band** or **Restage grid**.
Owned keyboard and cello NPCs receive a compact piano stool and separate seated
pose; other instruments and players remain standing. Keyboards use their built-in
music rests. Other NPC instrumentalists receive a separate music stand. Printed
sheet booklets are part of the holder NIFs, with no extra paper attachment.
The leader's movement does
not move the stage. Switch to Standing and restage to remove the seated helpers.
**Remove owned NPCs** and Finish/session release clean up managed performers and
their temporary visual props. Stop retains the formation.

The local preflight checks floor height, slope, footprint, headroom and walls in
bounded batches. The server chooses grid X/Y/yaw and checks supplied floor heights
against the captured leader position. These are client-assisted placement checks,
not an independent server collision simulation. Stools/stands are expiring visual
attachments with no furniture collision or inventory entries. Unsupported leg
rigs fall back to standing; custom body proportions still need calibration.

Formation setup confirms each spawned/reused NPC's actual cell and position
before completing. A queued move that never applies is retried, then reports an
error rather than starting playback with an overlapping old formation. Package
41 requires the server build with spawned/owned actor teleport support; the
client synth API and wire protocol remain unchanged.

Pose tuner has independent **keyboard_seated** and **cello_seated** profiles.
Standing calibration exports remain in their existing reference frame. Replacement
model dimensions differ, so old personal tuning may need Reset and refinement.
The timpani currently uses wooden sticks rather than felt-headed mallets.

All replacement orchestral models and new stage furniture have CC BY 4.0 credits,
source links and download hashes in the asset bundle's `sketchfab-models.json`
and `ATTRIBUTION.txt`. The existing credited Yamaha/stand and vanilla lute/drum
are retained. Conversion instructions: `scripts/procedural-synth-assets/README.md`.

## Band listening and room acoustics

Open **Band > Listening**, or **F9 > Listening** as a performer/observer. These
preferences save on your client and apply while the Studio window is hidden.

- **World** retains each instrument's position with gentler distance attenuation.
  The default full-volume radius is 250 game units and rolloff is 0.45; both are
  adjustable. Instruments fade out smoothly between 2400 and 3000 game units.
- **Balanced** centers the selected band's existing outputs at equal listening
  distance, retaining the song's faders and dynamics. Auto selects your open
  Studio or accepted band; observers can select a loaded band explicitly. Other
  bands retain their world positions. This is a centered mono monitor, with no
  second score/decoder or duplicated voices. The normal audible range still applies.
- **Headphones** centers your open Studio session or accepted band and mutes
  other Studio performances and the room return on your client. If neither is
  active, only local previews and ordinary game audio remain audible. The setting
  persists locally and requires native synth API 42.
- **Room acoustics: Auto** estimates room dimensions/enclosure and shape using
  bounded wall/ceiling collision probes around the audio listener. One shared
  instrument environment return supplies early reflections and a late tail;
  dimensions, shape and adjustable surface absorption control delay, decay,
  diffusion and high-frequency damping. Open sky removes the indoor return.
  World-mode direct paths become quieter/muffled behind geometry; Balanced
  bypasses direct obstruction and can retain the room return.
- **Dry** bypasses the room return and sampled obstruction. Reflection level and
  surface absorption are local controls. If OpenAL EFX is unavailable, monitoring
  and attenuation still work with a dry fallback.

Geometry and materials are approximations: this is not ray-traced wave acoustics
or automatic material recognition. Connected rooms, diffraction, authored room
zones/presets and stereo monitoring remain follow-ups. Geometry work runs outside
the audio callback: at most two room rays and one direct-path ray per update,
limited to 20 updates per second, with shared room parameters smoothed in native
code. Project instrument effects and the game's ordinary sound environment stay
separate. Changing listening modes keeps the existing song clock and audio streams.

## Studio UI refreshes

Package 47 keeps the shared numeric slider's bar, caption, value field and fill
persistent during drags. Track volumes update quietly; Studio defers pending
structural redraws until mouse release. This includes timeline BPM edits, mixer,
band, recording, Synth/effects, listening and pose controls. The local monitor
volume fill and percentage update immediately, including external changes,
without replacing the window. Timing edits still require stopped playback.

Package 46 preserves open Studio/Synth dropdowns across background status and
catalog refreshes, including their filter and scroll position. Replacing the
document or navigating to a different page still dismisses stale choices.
The Mixer master slider now updates output gain and its existing fill without
rebuilding track rows or recompiling the score; Undo/Redo and saves retain it.
Unchanged track meter text is no longer resubmitted every meter tick.

## Live pose tuner

Package 43 applies the October 29 exports for seated keyboard/cello, violin,
timpani, trumpet and flute (the later flute export). Seated defaults include
the exported foot/leg and stool calibration. Standing keyboard/cello, lute,
hand drum and clarinet retain their previous defaults. Reset and Preview Off
use these updated profiles; saved overrides remain relative to reference 37.
Package 45 adopts the later October 29 timpani export, raising its left and
right hand targets by 6.5 and 5 units respectively. Other instrument defaults
are unchanged.

Package 38 makes the approved cello, trumpet, violin, lute, flute, clarinet and
hand-drum exports the defaults, including palm angles, elbow direction, finger/
note motion and bow offsets. Keyboard and timpani retain their previous poses.
Reset and Preview Off use these approved defaults. Rotations retain a fixed
package-37 reference frame so an existing saved export cannot apply them twice.

While a song plays, open **Band > Pose tuner**. Observers can also open **F9 >
Local pose tuner**. The compact window replaces the main Studio view while
playback continues. Drag its title bar to move it. Pick a physical instrument
with the dropdown or arrows; this edits its profile, not a track's instrument
assignment. All performers using that instrument on your client share the preview.

- **Prop:** position and rotation offsets; bows/mallets have attachment controls.
- **Left / Right:** wrist target, palm rotation, elbow direction, finger curl and
  note-motion amount. Use these before individual bone overrides.
- **Legs:** on **keyboard_seated** or **cello_seated**, choose Pelvis, Left leg or
  Right leg. Adjust seated body position, each foot target and foot rotation,
  and knee direction. Foot targets offset the unposed foot in actor-facing game
  units. The IK preserves leg lengths; unreachable feet are reported in status.
  **View seat** and **View feet** frame the lower body without changing the pose.
- **Bench:** independent stool position, rotation and uniform scale (0.25–3).
  Position uses actor-facing coordinates relative to the actor's feet. It does
  not move the actor, instrument or foot targets. Tune the seated profile that
  matches the NPC; keyboard and cello furniture can have different settings.
- **Bones:** arm/hand/finger and thigh/calf/foot/toe bone-local offsets added after IK. Large translations
  can separate joints; keep them small. Missing rig nodes have no visible effect.
- **Camera:** choose a performer, front/side/rear/above views, orbit, elevation,
  distance, height and horizontal framing. It also works for your own performer.
  Closing or releasing the camera restores the previous view.
- **Export:** export the selected instrument or all profiles. Copy the text or
  tell the developer after exporting; the same block is written between
  `[StudioPoseExport BEGIN]` / `[StudioPoseExport END]` in the client log.

Sliders, minus/plus buttons and valid numeric input update live. Hold Shift for
finer slider/arrow steps. Positions use game units in the instrument's chest/feet
anchor frame. Rotation offsets use degrees, composed Z * Y * X with OpenMW's
named rotation helpers against the original reference, not the newly calibrated
default. Bone offsets use each bone's local frame. Prop and wrist
positions are independent. The placed keyboard itself stays fixed; its hand
targets are calibrated relative to the keybed instead.

**Save locally** persists only changed values in player storage. **Reload saved**
discards unsaved edits for all instruments; **Reset instrument** restores that
instrument's defaults (save afterward to persist the reset). **Preview Off**
temporarily uses the source defaults. Close keeps unsaved tuning until reconnect;
F8/Studio returns to the main editor. Tuning never edits the song, physics,
inventory or another client's poses. No exported code is loaded automatically.
Leg/foot and bench controls are included in the same save, reload, reset,
preview toggle and export as the hands. Old arm-only saves receive the unchanged
seated defaults for the new controls. Missing optional toes are ignored.

## Standing bands and orchestral instruments

The nine instrument profiles use local arm IK and note-driven wrist/finger
motion. Finger flexion follows the available rig's palm and finger axes.
Package 40 replaces the original generated orchestral geometry with credited
Sketchfab models and keeps the existing calibration frame. Native front, side
and overhead inspection checks model orientation and starting grips; the live
tuner supports further refinements for individual rigs.

Import or create a song, open **Band**, then choose **Auto NPC band**. Drum lanes
share one drummer. Melodic parts share a performer when their physical instrument,
sound parameters, preset, role and program-following setting match. Tracks remain
separate: notes, patches, samples, automation and mixer controls are preserved.
The server hires or reuses the required owned NPCs, up to 32, places a grid ahead
of the leader, and turns each performer toward the captured leader position. Use clear,
level ground with enough room: floor and obstruction preflight rejects unsafe
footprints. NPCs retain their chosen posture when playback stops. Walking away does not move the stage;
**Formation → Restage bound NPCs** explicitly moves the current lineup. Members
and tracks have separate eight-row pages.

**Leader plays: On** reserves a compatible keyboard group for the owner's placed
keyboard. If no keyboard group exists, the first melodic group (or percussion
for an all-drum song) plays there instead. With the Yamaha stand, setup aligns
the leader on its playing side; note-driven arm, wrist and finger motion runs
for the owner and observers. Turn this off to conduct an entirely NPC lineup.

Auto setup enables the saved **Auto routing** setting. Play rebuilds a changed
song's required lineup before starting and removes surplus owned hires, including
older unbound ones. Stop keeps the formation ready. Finish, disconnect or losing
the editor session removes its managed NPCs; another active band's claimed NPCs
are preserved. **Remove owned NPCs** also removes unbound hires and disables auto
management. Manual output, binding or NPC instrument changes turn auto routing
off and expose **Stage current lineup**. Click a bound NPC's instrument to change
it in place. To add a performer, click **Bind performer**, choose **Hire an NPC
and choose its instrument**, then assign tracks to that member under **Track
outputs**. New hires use the current formation. Save the named project to keep
the routing, member settings and formation. Reopen it from **Projects** and use
**Play song** or stage it to restore any previously removed performers.
Automatic
routing supports Undo; world spawning/removal/alignment is not undone, and a
managed song recreates missing performers on the next setup/play.

Click a part in Band and use its instrument selector to choose keyboard, lute,
drum, violin, cello, trumpet, flute, clarinet or timpani. The physical model is
saved separately from its sound. MIDI programs choose initial props; saved choices
take precedence. An explicit MIDI program also takes precedence over the prop
when selecting Orchestra sounds. GM timpani (program 47, or 48 in one-based
lists) retains its tuned timpani sound across all sound sets rather than using
the broader strings-family preset. Channel-10 percussion remains a drum kit.
**Orchestra** is a whole-song sound set, and **Orchestral / Cinematic**
contains six editable synthesized starting patches. These approximate acoustic
instruments; they are not orchestral sample libraries. F9 exposes the same nine
held-instrument choices for player performers.

The keyboard uses the combined Yamaha and X-stand model, anchored to the floor.
Lute fretting/strumming, keyboard presses, alternating drum/mallet strikes,
bow strokes and wind finger motions have separate arm/wrist/finger profiles.
Violin/cello include bows; timpani includes two mallets. The cello currently uses
a provisional standing stance. Chairs, music stands, further instrument families
and large-ensemble listening/performance refinement remain on the roadmap.

Install the complete optional asset bundle on each client. The original orchestral
props, textures and inventory icons are generated by
`scripts/procedural-synth-assets/generate_orchestra.py`; their notice and the
existing Sketchfab model credits are retained in `ATTRIBUTION.txt`. The six new
inventory records use IDs `fetcher_studio_<instrument>_v1`. Missing models are
reported in Band; playback remains available with a fallback prop. The matching
native client updates moving attachments without recreating their meshes each frame.

## Local use

The test server launcher checks its UDP port and holds a launch lock, preventing
two server processes from sharing the fixture port/database. If it reports an
existing server, connect to that process rather than launching a second copy.

From the OpenMW repository in PowerShell:

```powershell
cmake --build MSVC2022_64 --config RelWithDebInfo --target openmw openmw-server --parallel 3
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/setup-procedural-synth-test.ps1
```

The setup creates `C:\serena_workspaces_directory\fetcher-simulator\test-server\procedural-synth`. Run its `launch-test-server.bat`, then `launch-test-clients.bat`. This uses a copy of the user's current `fetcher-simulator\launch-test-clients.ps1` workflow, with Synth A and Synth B, port 25567, separate binaries, profiles and a separate SQLite database. The existing root test binaries, Mario/Sith Soldier profiles, Starwind content configuration and original test database are preserved.

The first setup reads the original local database in read-only mode and copies only the `ass` account and its public-key registrations into a new database. It creates two vanilla Imperial characters. A local authentication key is copied privately into this fixture. Neither keys nor account/database files are committed. An existing destination database is preserved on subsequent setup runs. Stop fixture processes before rerunning setup.

Both players start in vanilla `ToddTest`, near `(2175,2176,-703)`. The server places one **OpenMW Synthesizer** at `(2175,2256,-703)`. Setup installs the included, hash-verified Yamaha keyboard and X-stand assets for both local profiles and configures the runtime activator to use them. Add `-VanillaSynth` to setup to use the original lute mesh instead. Activate the instrument to acquire the editor. A second player can listen; concurrent editing is denied. Mouse keys hold until release; pressing lower on a key increases velocity. Z/S/X/D/C/V/G/B/H/N/J/M/comma play chromatic C4â€“C5 when a text field is not consuming input. Hide, Escape or F8 hides the editor and releases manually held keys while MIDI, spatial audio, arm posing and the session heartbeat continue. Normal game camera controls are available while hidden. F8 or activating the same instrument reopens the editor without restarting playback; draft preset names and selection are preserved. Finish stops playback and releases the session. Neither the performance package nor the MIDI test probe steers a camera. Add `-ResetStage` to explicitly back up and reset the fixture stage/character positions; ordinary setup preserves saved positions.

For the scripted live probe, add `-LiveProbe` to setup, then run the same launchers. It opens the actual editor, plays a chord, changes waveform/cutoff, saves and reloads presets, closes and reacquires. Finally Synth A holds note 76 and logs `READY abrupt disconnect`; terminate only that fixture client to exercise observer takeover. Synth B then plays briefly and logs `PASS observer takeover complete`. Rerun setup without `-LiveProbe` to move this optional probe out of the package directory and return to interactive use. The probe saves its own `Integration Tone` presets only in the isolated fixture database.

The editor also has MIDI previous/next, **Play MIDI** and **Stop** controls. Setup copies the locally installed Bardcraft MIDI directory into an isolated data directory; it copies no Bardcraft ESP, scripts or samples. Override its source with `-BardcraftDataDirectory 'C:\path\to\Bardcraft'`. Other installations can supply their own `.mid`/`.midi` files under a configured data directory's `midi/` folder. Files are discovered on the first frame even when resuming a saved multiplayer character. Original mod/song files are preserved and are not redistributed by this repository.

Format 0/1 MIDI with PPQ timing supports merged tracks, tempo changes, running status, velocity, sustain pedal and note cleanup. Imports retain SMF track names, channels, program metadata and tempo maps. Each (SMF track, MIDI channel) becomes an independently assignable part; channel-10 percussion is split further by pitch, with kick/snare/hat synth defaults. Program changes, pitch bend and expression/volume controllers do not alter the assigned sound. Imports exceeding 32 parts including existing clips are rejected explicitly. Imports are limited to 512 KiB, 64 tracks, 60,000 retained events and 30 minutes; parsing yields between bounded groups of operations. Playback stops on long frame stalls or excessive density instead of bursting stale notes into the server. Manual playing, preset loads, Stop, Finish, disconnect and session loss release playback. MIDI notes use the same validated note transport and 3D synth as live playing, rather than transferring audio or MIDI files to listeners.

During a session both clients pose the authenticated performer's upper arms, forearms and hands toward the instrument. Two-link IK preserves arm lengths and clamps unreachable targets; live notes add small wrist/target pulses. This first pass does not animate keyboard keys or fingers. The default test asset combines a wider Yamaha keyboard and X-stand, with the keys approximately 89 units above its floor origin. Hand contact and posture still require visual tuning for different races and positions; unreachable targets cannot be reached by stretching the skeleton. The pose does not move or turn the actor. Finish or session cleanup restores normal animation, with a native half-second expiry as backup.

Use `-MidiProbe` for the disposable two-client Greensleeves/arm-pose test. It implies `-LiveProbe`; setup without either flag restores interactive mode.

## Studio workflow

Both views share a local window toolbar. Drag **Drag to move**, resize with the
bottom-right mint grip, and use **Scale - / +** to change text and control sizes
(75-200%, bounded to fit the current viewport). **Fullscreen / Restore** toggles
an in-game full-viewport view and restores the previous window geometry. Window
position, size, scale and fullscreen preference are saved in local player Lua
storage and survive view switches and reopening; they are not sent to the server.

**Monitor Volume (local)** controls the same **Player Instruments** category as
Options > Sound. It affects every procedural instrument you hear, including other
players, independently of Effects and background Music. Game Master still applies.
The Studio Master and track faders remain the shared project mix; monitoring does
not modify presets, projects or other listeners. Native `openmw.synth` version 3
provides `getMonitorVolume()` and `setMonitorVolume(0..1)`; setters validate finite
values and apply to already-playing streams on the engine thread.

The bar-count dropdown selects from 1 through 16 bars. It changes playback length
without deleting later drum steps or piano notes. Each clip retains 256 steps;
hidden bars survive Save/Load and return when the loop grows. Earlier 1-4-bar
projects are padded on load while retaining their existing composition.

Activate the keyboard and click **Studio**. The tabs switch between **Synth**,
**Mixer**, **Piano** and **Drums**, using one window so only one view captures game
input. F8 / Hide / Escape preserves playback and reopens the last view; Finish
releases the instrument and every channel. Cameras remain under normal game control.

1. Choose a local or server-library MIDI from the song dropdown and click **Import**.
   **Play song** uses the whole song and its tempo map. **New song** creates an
   editable document without an imported file; Song sets its bar count and loop.
2. **Mixer** assigns saved sounds/samples, levels, mute/solo, effects and outputs.
   **Duplicate track** copies the selected part's notes, sound, mix and routing.
   Four track-page ranges cover parts 1-32 without shrinking the controls.
3. **Piano** edits imported or authored notes. Click to add, drag to move, drag
   the right edge to resize, or right-click to delete. The dedicated editor
   fullscreen button expands the work area; Escape returns to the Studio page.
4. **Drums** edits 16-step bars, up to 16 bars per pattern. **Duplicate lane**
   copies its settings/hits; **Delete lane** removes it. **Clear bar** clears the
   current bar across drum lanes. **Delete bar** removes that time slice across
   legacy drum/piano patterns and shifts later pattern data left; one bar remains
   as the minimum. These operations support Undo. Authored song/clip notes are
   edited separately in Piano/Arrange.
5. **Play clips** plays piano-roll notes, placed clips and drum hits within the
   selected 1-16-bar pattern length. Editing a specific clip source auditions
   only that source. **Play song** plays the complete arrangement instead.
6. **Arrange -> Capture pattern** (also **Drums -> Arrange pattern**) converts
   the current pattern into one reusable source/placement per populated part,
   retaining each sound/sample and selecting the placements together. Captured
   notes move into those sources once; later authored song notes stay in place.
   Duplicate/move the selected group to repeat a multi-instrument phrase. Song
   length is independent of pattern length and extends when authored placements
   go past its end. Extend shortened patterns before capture if hidden legacy
   hits/notes remain. Arrange fills the available window with explicit zoom.
7. **Samples** searches installed paths and voice-line text using the same
   installed-dialogue and fallback transcript resolver as **/voicelines**.
   Assigning a sample to a drum lane sets its trigger to the sample root for
   original-speed playback; existing deliberately pitched lanes retain their
   saved pitch. **Match root** resets such a lane explicitly.
8. **Recording setup -> Count-in click** defaults on independently of the
   ongoing metronome. Recording settings, including click volume, are local.
9. **Projects / Save / Load** stores named projects and recovery snapshots in
   authenticated per-character server SQLite storage. Sound presets are separate.
   MIDI/sample VFS references are saved, rather than copies of installed audio.

A document supports 32 total parts, including percussion lanes split from MIDI
channel 10. This is separate from MIDI's 16 channels per port: several file tracks
can share a MIDI channel and remain separate Studio parts. Imports over the part
limit fail explicitly. Native Studio lanes have at most eight voices each, while
the manual synth retains its 1-32 voice control. Scores, source notes, arrangement
placements and event density remain bounded; see the later feature sections.

The client has a 128-unit audio resource budget shared by all heard instruments.
Each configured Studio timbre costs one unit, and each Studio output stream costs another;
this is neither a track count nor a polyphony setting. Two complete 32-part
keyboards therefore use 66 units before their manual/monitor instruments or extra
band outputs. CPU demand still depends on simultaneous voices/effects, so the
resource guard does not guarantee every 128-unit workload runs in real time.

Use **-DawProbe** with local setup for the disposable two-client parts/mixer,
hidden playback, drum/piano and server-project round-trip test. It implies the
probe package; setup without probe flags restores normal interaction.

## Files and architecture

* `apps/openmw/mwsound/proceduralsynth.{hpp,cpp}`: standalone DSP/control engine; no Lua, OpenAL, VFS or sample-file dependency.
* `apps/openmw/mwsound/synthdecoder.hpp`: procedural mono PCM decoder for existing OpenAL streaming.
* `apps/openmw/mwsound/{sounddecoder.hpp,openaloutput.cpp,soundmanagerimp.*}` and `apps/openmw/mwbase/soundmanager.hpp`: interactive streaming and spatial source lifecycle.
* `apps/openmw/mwlua/synthbindings.*`, `luabindings.cpp`: the player-context `openmw.synth` API.
* `apps/openmw-server/scripts/procedural_synth{,_schema}.lua`: ownership, validation, relay, runtime activator and persistence.
* This package's `client/{global,player,editor,studio,workstation,midi,window,controls}.lua`: activation, native channel lifecycle, sound/Studio views, transport/clip editing and SMF import. `shared/schema.lua` and `shared/project.lua` are checked against their server copies by tests.
* `scripts/procedural-synth-tests`, `scripts/test_procedural_synth*.lua`, `scripts/setup-procedural-synth-test.ps1` and `scripts/seed-procedural-synth-test.py`: unit tests, client harness and disposable local setup.

DSP is 48 kHz mono, converted to signed 16-bit PCM for OpenAL spatialization. Each voice has two oscillators, amp ADSR, filter ADSR and a resonant low-pass state-variable filter. Sine, additive band-limited triangle, PolyBLEP saw/square and deterministic white noise are supported. A per-voice exponential pitch envelope provides falling kick-drum pitch. Synth Kick, Noise Snare and Closed Hat are native synth presets. There is a shared sine LFO for pitch, filter or amplitude modulation. Continuous values and waveform mixtures are smoothed; output uses a soft limiter. Default polyphony is 16, configurable from 1 to 32, with oldest-voice stealing. There are at most 128 native resource units across the whole client (configured timbres plus spatial streams). Studio parts share output streams and use at most eight voices each; the manual synth retains its 1–32 voice control. Running out of sources stops the transport with a message.

Only OpenAL's existing stream worker renders PCM. Controls use fixed-size command storage (256 commands) and a mutex which the audio reader only tries, never waits on. Overflow clears queued commands and requests voice release. Parameter snapshots and all voice/filter/oscillator storage are bounded. Interactive decoders use three 10 ms queued buffers and a 5 ms worker cadence while active. Ordinary streams retain their six 125 ms buffers and normal 50 ms cadence. No continuous PCM is sent over the network.

SoundManager owns streams attached to world references. They use normal environmental processing, Player Instruments/master volume, fixed musical pitch independent of simulation time, 100-unit reference distance and 3000-unit maximum distance. Cell unload, object deletion/disable, explicit close, ten seconds without native keepalive, sound clear and backend shutdown clean up streams. Lua also drops instances on cell change, invalid references, disconnect and missing server liveness.

## API

Available to player scripts on a compatible binary:

```lua
local synth = require('openmw.synth') -- version == 16, sampleRate == 48000, maxUnits == 128
local instrument = synth.create(worldObject) -- spatial source; throws when unavailable
instrument:set('wave1', 2)           -- false for unknown/out-of-range/nonfinite values
instrument:noteOn(60, 0.8)           -- MIDI pitch 0..127, velocity 0..1
instrument:noteOff(60)
instrument:allNotesOff()             -- envelope release, clears pending notes
instrument:keepAlive()              -- call at least every few seconds while in use
print(instrument.peak, instrument.voices, instrument.closed)
instrument:close()                  -- idempotent; no further playback
```

`synth.parameters[name]` exposes immutable `min`, `max`, `default`, `discrete` metadata. `peak` is generated PCM peak before spatial attenuation, not a microphone or final output meter. The package's optional `I.ProceduralSynth` interface exposes `status`, `noteOn`, `noteOff`, `setParameter`, `presetCommand` and `close` for other client scripts/input methods, subject to an owned editor session. Older clients without native module version 16 show a compatibility message on activation instead of acquiring a lock.

Interface version 4 adds `studio()`, `workstation()`, `importMidi(path)`, `saveProject()` and `loadProject()`, plus per-channel meter/parameter summaries and transport time in `status()`. Version 3 added `hide()` and `show()` and the `status().editorVisible` field; `editing` continues to mean owning the session, including while hidden. `close()` retains its original meaning of stopping playback and releasing ownership. Interface version 2 added `midiSongs()`, `playMidi(catalogPath)` and `stopMidi()`. Native `openmw.animation.boneTransformsVersion == 1` adds `getBoneNames`, `getBoneTransform`, `setBoneTransform` and `clearBoneTransform`; see `files/lua_api/openmw/animation.lua` for coordinate spaces, threading, validation and expiry. Transform reads return the matrix and a rotation-only transform, with an option to exclude scripted offsets for IK. `openmw.mp.getPlayerObject(serverGuid)` resolves the authoritative performer to the correct local/remote model in `onFrame`. These visual APIs are independent of the synthesizer. Older clients with no bone extension can still use the audio/editor, with the pose omitted.

The melodic controls are editable: both oscillator waveforms/levels/tuning/fine tuning, oscillator-2 enable, amplitude ADSR, cutoff/resonance, filter-envelope amount/ADSR, LFO rate/depth/destination, volume, gain, voice limit, pitch-envelope amount and pitch decay. The dark editor includes numeric feedback, amplitude-envelope graph, theoretical oscillator preview, output peak/voice count, and mouse/PC musical input. Graph/meter updates are bounded and do not rebuild the entire editor each frame.

New, Save, Save As, Load, Rename, Delete and Reset are implemented. The arrow controls select a catalog entry; Load applies it. Built-ins are Soft Pad, Plucked String, Retro Lead, Bass, Flute-like, Synth Kick, Noise Snare and Closed Hat and Open Hat. Built-ins are read-only; Save on a built-in creates a personal preset. Each character has up to 32 personal presets, stable monotonic `p:N` identifiers and 64-byte names. Existing data is isolated in the `ProceduralSynth/presets` character-storage namespace. Format version 1 fills absent fields with defaults and refuses unknown future versions without overwriting them.

## Server and protocol

Install the three server Lua files through the existing release-files list and add this package directory to the configured server package root. `server.omwscripts` includes the server script, but it returns an empty module unless `Config.PROCEDURAL_SYNTH_ENABLED = true`; default configuration is disabled. Compatible binaries must already be installed on clients. Generic production placement remains an explicit operator operation, for example the existing admin `/placeat fetcher_procedural_synth_v1 1 100` command. The automatic test placement settings are only generated in the isolated fixture.

Existing reliable custom Lua events carry `Synth_Request` client-to-server and `Synth_Message` server-to-client. A client global activation handler forwards only the synth activator to its player script. Acquisition resolves an actual server-placed mpNum and verifies its record, authoritative cell and distance (300 units). The existing server `Activate` intent hook also recognizes the synth. Sender pid/characterId are supplied by the native authenticated bridge; payloads cannot choose a different owner or storage character.

Every owned session has a server epoch, input sequence, output sequence and preset revision. Requests and nested project documents are whitelisted and bounded; preset fields are whitelisted and finite. Notes have a 40/sec, burst-80 token bucket; full parameter updates are coalesced to 10 Hz by the client and limited to 12/sec, burst 16 by the server. Preset operations, acquisition, sync and heartbeat have separate budgets. Note-off/panic/close bypass the musical bucket; redundant note-offs/panic are discarded so they cannot become an unlimited relay. Queue/rate overflow uses release instead of leaving a partially accepted chord held. The controller plays locally and receives no duplicate note echo. Channel IDs 1–32 identify DAW timbres; channel 0 is the original manual synth. Note ownership is keyed by channel and pitch. Channel parameters/levels precede notes and are included in late-listener snapshots. The live 40/sec, burst-80 note-on budget is shared across the whole project; preloaded native scores instead use 256/sec, burst 512. Off/panic remain safety operations; stopped/deleted tracks release their sources.

An 8-second lease renewed every 2 seconds, authoritative object/range checks, disconnect and cell-change handlers release ownership. Server liveness reaches listeners every two seconds; silent transport loss expires client audio. Clients in the same or loaded actor cells receive state. Newly relevant listeners get current parameters before future live notes and never receive a historical note-on replay. Notes are intentionally not reconstructed midway through a held chord for a late join.

## Model and delivery

The fallback is the vanilla Morrowind `meshes/m/Misc_de_lute_01.nif`, confirmed from the original Morrowind record. A runtime activator uses this existing mesh, so no ESP or extra asset install is required.

The default custom model combines **Yamaha keyboard** by **Rapunzel123** (Sketchfab UID `ed15fc0df2d244a583e2ac0929b57045`) and **Keyboard X Stand** by **Michael Perez / pixelflygraphics** (`d76fd9cba4234dd1891581c2df6b7b00`), both CC BY 4.0. The user supplied the downloads; source metadata and hashes are recorded in `stage-provenance.json`. Full source links, attribution, license and adaptation details accompany the runtime bundle in `files/server/optional-assets/fetcher.procedural-synth`. Preserve these notices when distributing it. The older Casio model and its notices remain available as an alternative.

The combined Morrowind NIF is 104 × 30.16 × 111.68 game units, with its origin on the floor, 12,189 visual triangles and seven box colliders (84 triangles). Four diffuse DDS textures preserve the keyboard's original material assignments and the stand atlas; two optional `_n.dds` normals are included. Textures have mipmaps. The actual exported NIF was reimported and rendered for inspection. Conversion and packaging commands are documented in `scripts/procedural-synth-assets/README.md`.

Server Lua packages transfer scripts, not NIF/textures. For another installation, copy the entire assets bundle to a client data directory and add that directory to every client's `openmw.cfg` with `data="..."`. Install it on the server's configured data path as well, then set `Config.PROCEDURAL_SYNTH_MODEL = 'meshes/fetcher/synth/keyboard-stand.nif'`. No new ESP is required. The isolated setup does this automatically and verifies every manifested file before and after copying. Shared local profiles use one asset data directory. Keep the default lute configuration on servers whose clients lack the assets. Automatic mesh transfer is not implemented.

## Validation and remaining acceptance work

See `TEST-REPORT.md` for commands, observed live results and limits. In particular, event timing and nonzero procedural PCM do not establish perceptual audio quality, final speaker output, walking-distance attenuation or UI visual QA.

## Native drum machine and precise editing

Package version 5 requires native `openmw.synth.version >= 4`. The existing
version-1 preset/project formats remain supported. Missing new sound parameters
receive stable defaults: `drumType = 0` and `ampCurve = 1` retain the melodic
engine. Existing saved drum presets/project snapshots retain their old settings;
reload a built-in drum preset to select the new native drum engine.

In Studio > Drums, **+ Kit** adds Kick, Snare, Closed hat and Open hat as one
undoable edit. Individual lane buttons remain available. Click a lane to audition
and select it, then **Sound** to edit that lane directly. Drum presets select the
dedicated editor automatically; **Drum / Synth** switches engine family. Drum type
values are 0 Synth, 1 Kick, 2 Snare, 3 Closed hat and 4 Open hat.

Native drum voices have fixed tuning in Hz independent of incoming MIDI note,
separate exponential body/noise decays, noise high/low-pass filtering, a pitch
sweep, attack click and saturation. Hats use six inharmonic, band-limited square
oscillators alongside filtered noise; their metallic layer is filtered too. A
closed hat chokes open-hat channels belonging to the same placed instrument on
every listener. Repeated hits can overlap within the track's voice limit.
Drum decays specify time to -60 dB. MIDI note-off leaves a one-shot tail intact;
Stop, panic, session cleanup and source expiry still release it. The server keeps
one pending-release flag for accepted one-shot hits so Stop reaches listeners even
after all MIDI gates have ended; redundant panic remains suppressed.

All 41 native parameters are available across the two sound views. Click a numeric
value and press Enter or leave the field to apply it. Times display and accept
milliseconds by default (150 means 150 ms); explicit `0.15 s` is also accepted.
Frequency accepts Hz or `2 kHz`; percentages accept `75` or `75%`. Invalid/nonfinite
and out-of-range values preserve the previous setting. Time/frequency sliders are
logarithmic. +/- buttons adjust small increments; Shift makes continuous buttons
and slider drags finer. The melodic engine also has an amplitude curve control.
Studio tempo, swing and note-entry velocity use the same numeric controls.

Studio **Undo / Redo** (Ctrl+Z / Ctrl+Y or Ctrl+Shift+Z outside text fields) restores
project edits, including steps, notes, track additions/deletions, kit creation,
loop length, mix and track sound changes. History is local, bounded to 64 edits,
and is not saved or transmitted. Consecutive edits to one continuous value are
coalesced within 400 ms. Undo/redo stops playback and marks the restored document
as a new unsaved edit; loading a saved project starts fresh history. Standalone
manual-synth edits outside a project do not have project history.

Use setup **-DrumProbe** for the disposable two-client drum/history/choke/Stop and
SQLite round-trip test. It leaves Studio open for interface inspection. Setup
without probe flags restores interactive operation. The native DSP test accepts
`--preview <path.wav>` to render a normalized eight-second drum audition and beat
without the game; this is a test helper, not Studio WAV export.

Audio-clock scheduling, arrangement, recording, sampling, mixer effects and export
remain subsequent milestones. This change does not claim sample-accurate timing
or acoustic-drum realism.


## Native guitar/effects and starter banks (API 5, package 6)

The sound path now has a reusable native per-instrument insert after voice
summing and before instrument/channel level, the existing protective limiter and
OpenAL positioning. Manual playing and every Studio track use independent inserts.
Overdrive, hard distortion and asymmetric fuzz use 4x FIR interpolation/decimation;
continuous settings and mode transitions are smoothed. Amp Tone supplies three
broad bands; Speaker supplies small/open/dark bandwidth models. These are simple
speaker filters, not cabinet impulse responses or replicas of branded amps.

A noise-excited fractional-delay Karplus-Strong string supplies the guitar source.
String decay, damping, palm mute and pick position shape the pluck. Picking velocity
also affects brightness. This is a basic physical string model; recorded guitar
articulations, strumming input, bends/slides and external audio input remain future
work. Its delay storage is preallocated (1 MiB per native instance); rendering and
plucking allocate no memory. Active inserts introduce 16 samples of FIR delay,
with a matching delayed dry signal. The original bypass path has no added delay.

Open Synth or a track's Sound editor, then choose **Browse**. **Bank >** cycles
All, Guitar, genre groups and Personal. Select a sound, then **Load + Audition**
to apply it and play a short note. This replaces that instrument's working sound;
Studio Undo restores its previous patch. Use **Effects** for drive/tone/mix/output,
amp EQ and speaker settings. **Guitar / Synth** switches the melodic source.
In **Studio > Drums**, choose **Kit: ...**, then **+ Kit** for a four-lane starting
kit. General, Rock, House, Trap and DnB kits are available; adding a kit is one
undo action and preserves other tracks. Presets and kits do not replace notes.

There are 45 read-only built-in sounds (the original 9 plus 36 new starting
sounds), including eight guitar patches and genre-oriented basses, keys, leads,
pads and percussion. Genre groups cover rock/metal, blues/funk/jazz, house/techno/
trance, hip-hop/trap/lo-fi, DnB/dubstep, pop/synthwave/disco, ambient/cinematic and
chiptune. They are synthesized starting points, not realistic acoustic libraries.
Personal patches retain their existing 32-entry limit and Save As behavior.

New parameters are appended after the original 41, for 55 total:
`instrumentType` (0 oscillators / 1 string), `stringDecay` (0.1-10 s),
`stringDamping`, `stringMute` (0-1), `stringPick` (0.05-0.95),
`driveType` (0 off / 1 overdrive / 2 distortion / 3 fuzz), `drive` (0-36 dB),
`driveTone` (200-16000 Hz), `fxMix` (0-1), `fxOutput` (0-2),
`ampBass`, `ampMid`, `ampTreble` (-12 to +12 dB), `cabinet` (0-3).
Missing new fields preserve old patches: oscillator source, drive/speaker off,
neutral EQ and unity effects output. Wire/persistence format version 1 remains
supported. Full sound snapshots, including effects, save with personal patches and
projects and replicate to observers/late joiners. Built-in updates do not rewrite
saved project snapshots. Native `openmw.synth` and `I.ProceduralSynth` are version 5;
the latter also exposes `sound(trackIndex)` (0 for the manual instrument).

Setup **-GuitarProbe** runs the disposable clean/metal two-client, history,
Stop and SQLite test. The native test helper accepts
`--bank-preview <parameters.tsv> <output.wav>`; generate its input using
`lua scripts/procedural-synth-tests/export-bank.lua <parameters.tsv> [Guitar]`.
This renders actual native patches; it is not a Studio export feature.

Design reference for the string model: Julius O. Smith, Physical Audio Signal
Processing, https://www.dsprelated.com/freebooks/pasp/Electric_Guitars.html .
The remaining transport/routing/editor milestones are tracked in ROADMAP.md.


## Native Studio transport (API 6, package 7)

Studio now compiles clips and imported MIDI into a bounded native score before
playing. One 48 kHz mono stream mixes up to 16 independent instrument/effects
lanes against one sample clock. Onsets, gate releases, overlapping same-pitch
notes, swing, loops and hat choke execute on the audio thread. Lua updates the
editor, prepares scores and handles control/network messages; a long game frame
no longer stops the sequencer or bunches its scheduled notes into a later frame.
The standalone manual synth remains an immediate instrument.

The existing Play clips / Play song / Stop controls select the native path.
BUFFER means a score is being transferred. Starting a performance normally arms
it for a shared server time 750 ms ahead. Looping clips repeat natively. Imported
MIDI retains its tempo map, sustain and note cleanup; added clips follow the MIDI
beat map. As before, Play song finishes at the song end; Loop controls repetition
of accompanying clips. Changing loop length or the Loop setting stops playback;
press Play again. Step/note/swing edits during playback prepare a replacement
score for a future bar boundary, retaining the old score until that point.
Sound and mixer edits update their independent native lanes directly.

Only the authenticated performer can upload/start/replace/stop a score. The
server validates sorted onsets, finite/bounded durations, configured lanes,
40 note-ons/sec with burst 80 (including loop boundaries), and at most 4096
outstanding gates. A score holds at most 60,000 note spans / 30 minutes, encoded
as 11-byte records (LE onset and duration in samples, lane, pitch, 7-bit velocity).
Uploads use bounded 2816-byte chunks; pending uploads expire and Stop cancels
both uploads and scheduled playback. Rejected/incomplete scores never become
listener performances. The client sends up to 32 chunks/sec, burst 8; server
limits and ownership checks apply independently.

The server caches the current compiled score and its start timestamp. Relevant
listeners, including late joiners, receive the score, instrument states and
clock anchor; they do not need the performer's MIDI file or frame-dispatched note
messages. A late join seeks to the current phase and enters on future attacks;
it does not replay historical attacks or reconstruct already-held sustained
notes. Stop, Finish, session loss and cell changes cancel future scheduled notes.
The existing session/liveness timeouts still apply to prolonged hangs/disconnects.

Clock synchronization uses RTT-filtered server echoes and several startup
samples when the first RTT is high. Native start/replacement accounts for queued
OpenAL audio; the UI uses an estimated audible position rather than the render
cursor ahead of it. Tracks within a Studio stream share exact sample positions.
Separate machines use estimated start alignment; device clock drift, driver
latency and network asymmetry are not solved by this milestone. Continuous drift
correction and audio-device loopback measurement remain future work.

Native `openmw.synth.createStudio(object)` returns a Studio with `configure`,
`set`, `noteOn`, `noteOff`, `releaseTrack`, `loadScore`, `start`, `replace`, `stop`,
`notes`, `trackPeak`, `trackVoices`, `keepAlive`, `close`, and read-only `playing`,
`position` (render cursor), `audiblePosition` (queue-compensated estimate),
`strikes`, `voices`, `peak`, `fault`, `closed`. `releaseTrack` releases its current
voices; `stop` also cancels the score. `maxUnits=128` bounds native instruments
plus streams globally; Studio lanes are allocated on the control thread and
retained for the session. No score construction, heap allocation or blocking
control mutex acquisition occurs in the render path. Each lane retains its
existing eight-voice Studio cap and independent effects. All lanes currently
feed the placed keyboard's mono spatial emitter; separate held instruments,
stereo buses and mixer sends remain planned.

Personal sound/project formats and their per-character SQLite namespaces remain
unchanged. Playback scores are transient; saved projects retain editable notes,
patterns, MIDI references, sound snapshots and mixer settings as before.
Use setup **-TimingProbe** only in the disposable fixture: it deliberately blocks
Lua for 1.5 seconds while asserting that native notes and position continue,
then exercises replacement, late listening, Stop and MIDI plus clips.


## Studio channel mixer (API 7, package 8)

Open Studio > Mixer > Mix on a track. Sound still opens the instrument editor;
the Piano tab opens the selected track's notes. The processor page provides:

- EQ bypass, 12 dB/octave high-pass (20-1000 Hz), bass shelf at 120 Hz,
  mid bell with adjustable 200-6000 Hz center (Q 0.7), and treble shelf at 6 kHz.
  Each EQ band has -18 to +18 dB gain.
- Compressor bypass, threshold (-60 to 0 dB), ratio (1:1 to 20:1), attack
  (0.1-200 ms), release (10-2000 ms) and makeup gain (0-24 dB). This is a
  feed-forward peak compressor with a 6 dB soft knee and no look-ahead.
- Post-fader track peak/RMS, compressor gain reduction, pre-limiter master peak
  and output master RMS. These are generated PCM levels before local monitor
  volume and world attenuation. Peak decay is about 300 ms; RMS averaging is
  about 150 ms. A master peak above 0 dBFS flags excess mix level.

The native C++ signal path is instrument/patch effects > channel EQ > compressor
> track level multiplied by project master > sum > existing protective tanh
limiter > spatial keyboard emitter. Moving a mixer fader no longer changes the
level entering patch effects or compression. Strong old patches can therefore
have slightly different gain staging than in earlier builds.

Mixer controls and bypass transitions are smoothed; the audio callback allocates
no strip buffers and never waits for the control mailbox. All 16 lanes stay on
the existing native Studio clock. Manual standalone synth voices retain their
existing instrument effects path.

Each project track stores an optional `mixer` snapshot. Older version-1 projects
default to bypassed EQ/compression. Project save/load and undo/redo include it;
loading a sound preset preserves it. Sound presets remain instrument-only.
The authenticated server validates and relays the settings and includes them in
late-listener snapshots. Client changes coalesce to the latest value per lane
with a bounded update budget; pending channel settings precede score commits.

Native API additions: `studio:mixer(track, values)`, `trackRms(track)`,
`trackReduction(track)`, `masterRms`, `mixPeak`, and read-only
`synth.mixerParameters`. `trackPeak` is now measured after the channel strip and
fader. Mixer table names are `eqEnabled`, `highpass`, `bass`, `mid`,
`midFrequency`, `treble`, `compEnabled`, `threshold`, `ratio`, `attack`,
`release`, `makeup`; times are milliseconds and bypass switches use 0/1.
Missing controls use native defaults; native and server bounds reject invalid
numeric states. Native synth API version 7 is required by this package.

Shared delay/reverb sends, buses, stereo panning, sidechains, brickwall limiting,
and separate physical destinations remain future mixer work.


## Two-octave keyboard and shared returns (API 8, package 9)

The instrument keyboard now spans C4-C6: 25 chromatic keys in the same width,
including the closing C. Mouse position still sets velocity and releasing outside
still releases the note. The existing physical-keyboard mapping remains C4-C5.

Click the preset name in Synth or a saved sound name in Studio to open the sound
selector. Click MIDI list in Synth or the MIDI name in Studio for the song list.
MIDI rows show only the song name; full paths remain internal for loading/search.
Both selectors support literal, case-insensitive filtering, a draggable scrollbar
and mouse-wheel scrolling. Only eight result rows are rendered at a time, even
with a 512-item catalog. Opening centers near the selection; filtering resets the
scroll position. Escape or clicking outside closes the popup. Typing a filter
cannot trigger instrument keys. Picking a sound loads it; picking a MIDI file
selects it for Play/Import. The popup closes on window rebuild, hide or Finish.

Studio > Mixer > Mix now includes post-fader Delay/Reverb sends on each lane.
Mixer > Delay / Reverb opens the shared return controls. One native delay and one
native reverb process the summed sends per Studio, rather than one pair per voice.
Old projects have zero sends and stay dry. Settings are project data, participate
in undo/redo, and replicate to listeners including late joiners.

Delay: 40-1500 ms, fractional read position, smoothed time changes, low-pass
feedback capped at 85%, bypass and return level. Moving time while playing glides
pitch. Reverb: eight damped feedback combs and four all-pass diffusers, 0.2-8 s
nominal decay, damping at 200-16000 Hz, bypass and return level. This is a basic
algorithmic mono room, not convolution or a model of a named hardware unit.

The signal path is now instrument effects > channel EQ/compression > track fader
> dry sum plus shared sends/returns > project master > protective limiter > mono
world emitter. Track meters are before master; master affects dry and wet output
together. Existing tails can continue after muting a track; Stop fades return
output over 10 ms, clears buffers and prevents queued tails from resurfacing.
No render-time buffer allocations or blocking control locks are introduced.

Native additions: mixer parameters `delaySend` / `reverbSend` (0-1),
`studio:effects(values, master)` and `delayPeak` / `reverbPeak`. Global effect
names: `delayEnabled`, `delayTime` (ms), `delayFeedback`, `delayReturn`,
`reverbEnabled`, `reverbDecay` (seconds), `reverbDamping` (Hz), `reverbReturn`.
Bypasses use 0/1; master is 0-1. Return meters are before master and spatial gain.

Late listeners receive settings and seek the current native score; delay/reverb
history is rebuilt from subsequent notes. Existing wet buffers are not transferred
across the network. Stereo output, tempo-synced delay divisions, auxiliary group
buses, automation and physical instrument routing remain later slices.


## Whole-song sound sets (package 10, native API 8 unchanged)

Previously, each new melodic MIDI part copied the manual synth's current patch;
GM program metadata was read but not used for assignment. GM percussion used
four basic families, with other notes falling back to snare.

New imports use the MIDI instrument family at the part's first note (including
program messages in separate setup tracks). Names help when no program exists;
otherwise an unidentified melodic part uses keys. Program changes later within
one part do not change its assigned Studio patch during playback. These are
approximations from our own synthesis bank, not a complete sampled GM sound set.
Six additional keys/string/organ/brass/reed/tom patches bring the built-ins to 51.
MIDI bass assignments compensate for the manual bass presets' octave-down tuning.

On Studio > Mixer, the Sound set arrows immediately apply Balanced, Rock, Metal,
Electronic, Lo-fi / Jazz, Chiptune or Ambient across existing tracks. Click the
name for the searchable/scrollable list. These are complete instrument-and-drum
arrangements; the separate + Kit button still adds four editable drum lanes.
GM toms use a pitched tom body; cymbals and other unsupported percussion remain
approximations and need more dedicated voices or sampling in a later slice.

Switching sets updates native track parameters while playback continues. It keeps
notes, timing, track identities, levels, mute/solo, EQ/compression, sends, returns
and master settings. One Undo restores the previous complete sound snapshots
(the existing project Undo stops transport). Individual sound edits mark the set
Custom. Existing saved sounds and same-file reimports are preserved; choose a set
explicitly to remap an older project. The selection and snapshots save per
character; observers receive ordinary bounded instrument-state updates. A full
32-track switch may reach listeners over multiple control-update frames.


## Portable keyboard (package 11)

Pick up is in the shared top bar of both Synth and Studio, beside the local
monitor control. It stops the performance, saves a changed Studio project to
your character, and transfers the keyboard/stand into inventory as one portable
item. An untouched empty editor does not replace an existing saved song. Drop
/place the item from inventory, activate it, then use Studio Load to continue
your saved project. Personal presets remain in the character library.

The item is Portable Synth Keyboard (weight 8, value 200), with an inventory
icon rendered from the credited keyboard/stand NIF. Existing placed activators
and newly dropped miscellaneous keyboard items both open the same synth. The
optional asset manifest installs the icon and model together; the vanilla-model
fallback uses the vanilla lute icon. Other clients need the same asset bundle.

The updated server adds mp.pickupPlacedObject(guid, mpNum, inventoryRefId), a
server-script-only operation. It reuses authoritative world-item pickup: fresh
player position, range/cell checks, inventory revision, source identity and the
atomic SQLite world-removal/inventory/tombstone commit. The client cannot supply
the replacement record ID. OnPlacedObjectPickup reports the native result to
server Lua; a client-supplied event cannot forge that completion. Errors leave
the keyboard/session available. The disposable fixture remembers a picked-up
initial stage keyboard instead of restocking it on every server restart.

This slice supplies a portable placed instrument. Band routing and held stage
props are described below. Native sample voices remain planned; the inventory
keyboard is not an equipped weapon or wearable.


## Band outputs (package 12 / native synth API 9)

Open Studio > Band. Up to eight named member slots can bind nearby placed
keyboards. Choose the destination for each track on the right; This keyboard
keeps the original workstation output. Track pages cover all sixteen lanes.
Member level and Mute affect that physical output, including its effects tails;
track faders, mute/solo, saved sounds and inserts remain independent.

Save stores member names, gain/mute, physical object identity and track-to-slot
assignments in the character project. Older songs migrate to This keyboard.
Bindings require the same placed object, record and cell; Missing, Busy and
Out of range members remain silent. Bind another object explicitly to replace
one that was picked up or removed. A reappearing original object rejoins at the
current song phase. Refresh instruments retries reservations/status. Instruments
are reserved to one Studio session; Finish/disconnect releases them.
Changing bindings or track destinations stops playback. Gain and mute change
while playing. Package 13 extends these slots to actor performers, as described
below.

Each physical output uses one native mono spatial stream with only its assigned
lanes. Scores share the server timeline, tempo map, future start/replacement and
queued-audio compensation. An empty home score retains the workstation clock
when every lane is routed elsewhere. Timing is scheduled in native PCM, with
separate device queues per output; continuous drift correction is not added.
Delay/reverb settings are shared, but each physical output has its own send sum
and tails. OUTPUT MAX meters show the loudest output, not a summed master bus.
The 128-unit native budget includes each Studio output stream plus its configured lanes.
Standalone manual/preview synth instances each consume one unit.

To add/preserve a second keyboard on the isolated test stage, stop its processes
and run setup with -BandStage. This leaves characters/projects/inventory intact,
backs up before adding a stage object, and does not add another copy on repeat.
-BandProbe implies -BandStage and enables a disposable automated A/B test,
including a QA-only server removal script. Re-run setup without -BandProbe
before normal play; the QA script is excluded from server.omwscripts.


## Player and NPC performers (package 13 / native synth API 10)

The Studio owner is the band leader: that player chooses parts, patches,
outputs and transport. Band > member destination now lists nearby players and
character-owned Studio NPCs alongside placed keyboards. Refresh instruments
refreshes that roster. Bind a player/instrument, assign tracks to the slot,
then use Invite if another invitation is needed.

Each player presses F9 to open Band / Performer. Carry the portable keyboard,
vanilla lute or vanilla drum in inventory, choose Ready for that instrument,
and Accept the leader's invitation. The leader can bind their own character and
choose Ready without a self-invitation. Decline, Not ready / holster and Leave band
are always available. An invitation only displays a notification; it never
opens a modal or takes over the observer's camera. F9/Escape closes the panel;
F8 returns to a Studio the player already owns. Ordinary camera controls remain
available with these windows closed. Self props/arm poses are hidden in first
person to avoid clipping through the camera; third person shows the performer.

Consent is connection/session scoped and expires with the session, disconnect,
death or Leave. Invitations expire after 30 seconds. Saved player targets use
native character IDs, never connection GUIDs or saved consent. Being ready
requires an actual server inventory item. Ready only supplies a stage prop while
that assigned actor output is playing; it does not equip an engine weapon.
Holstering silences the part; readying again rejoins the current song phase.
Leaving requires a fresh invitation. Unavailable destinations never fall back
to another performer or the workstation.

Create owned NPC performer makes a distinct persistent Studio NPC, owned by
the leader's character. Bind that NPC to keyboard, lute or drum. Dismiss this
owned NPC removes it and its roster entry. Other characters' performers and
ordinary game NPCs cannot be claimed by choosing a multiplayer ID or having
simulation authority. NPC ownership and stable band targets save in the server
SQLite database. NPC instruments are visual stage props, not lootable equipment.
This first pass retains ordinary NPC AI; it does not add followers, stage
blocking, combat overrides, or finger animation. Dead, missing or distant NPCs
stay silent. The compact keyboard is held; the standing keyboard remains placed.

Audio stays inside the native synth/Studio DSP: each assigned actor gets its
own spatial stream containing only its routed lanes on the common server song
clock. Lua resolves authorized actors, renders expiring bone-attached props and
runs two-link arm IK. New openmw.animation APIs setVisualAttachment,
clearVisualAttachment and visualAttachmentCount support loaded local/remote
actors with eight bounded keys and real-time expiry (0.05..2 seconds). Props
refresh without rebuilding their model each frame. They do not alter physics,
inventory, equipment or network state. Server bindings expose read-only native
character identity/health and getActorsInCell for owned-spawn recovery.

For local tests, stop the existing isolated fixture and run setup with
-PerformerStage to supply one vanilla lute and drum to Synth A/B. Existing
profiles, shared settings, projects and inventory are preserved. -PerformerProbe
also enables the disposable automated test; rerun without that flag before
normal play. Its QA removal script is never included in normal server scripts.


## Editable MIDI piano roll (package 14 / native synth API 10)

In Studio, choose a MIDI and Import (or Load your saved project). Open Piano,
select a MIDI track with the track arrows, then click Edit MIDI. This is an
explicit, undoable conversion of that part into saved note data. Its patch,
channel mix, member output and band slots stay intact. The original MIDI file
is never rewritten. Other parts remain source-backed until converted too.

- Click empty grid space to add a note. Click a note to select it; Shift-click
  adds/removes notes from the selection. Select all / Ctrl+A selects the track.
- Drag the selected notes to move their pitch/time. Drag a note's right edge
  to resize the selected gates. Preview is local; release commits one undo step
  and one native sequence update. Arrow keys nudge time/pitch.
- Copy / Ctrl+C copies selected intervals; Paste / Ctrl+V inserts them at the
  left edge of the visible time range. Duplicate / Ctrl+D copies them one grid
  step later. Delete removes the selection. Undo/redo use the existing history.
- Velocity changes selected notes, or the default for new notes if none are
  selected. Len -/+ changes the default new-note length. Note selection, view,
  snap, zoom and clipboard do not edit the saved song by themselves.
- Snap cycles 1/64, 1/32, 1/16, 1/8, 1/4 and Off. Imported notes are never snapped
  on conversion; grid-sized moves preserve their original off-grid offset.
- Zoom shows half, one, two or four bars. Use time arrows, the draggable time
  scrollbar or Shift-wheel to pan. Wheel scrolls pitch; Ctrl-wheel zooms time;
  Oct -/+ moves the pitch range. Up to 512 visible note widgets are rendered;
  zoom in when a dense view exceeds that display limit.

Play song plays the current imported/edited arrangement with its tempo map.
Select a different file and Import to replace the source arrangement. Play clips
plays the separate looping piano/drum clips. Edited MIDI parts play once on the
song timeline; they are not truncated or repeated at the 16-bar clip loop.
Original and converted parts share the same native PCM clock and physical band
routing. Live note changes use the existing scheduled bar replacement.

Save/Load stores converted notes, MIDI PPQ, source sound roles and a tempo-map
snapshot in the character's server SQLite project. An explicitly empty edited
part remains silent after load; deleting its notes never restores the source.
Once all source parts are converted, the saved arrangement can play without the
original file. Mixed projects still require that file for unconverted parts.
Sound-set cycling retains GM family/percussion roles even without the source.

Limits: 4,096 converted notes per part, 8,192 per project, 1,024 tempo changes
and a 30-minute native song. Refused conversion keeps the source part intact;
there is no silent truncation. Compact tick records bound the project payload
(ten bytes per converted note). Clip limits remain 128 notes/track and 512 total.
Source PPQ and effective sustain gates are preserved; sustain/control events are
baked into note lengths rather than exposed as editable controller lanes. The
bar grid assumes four quarter notes. Tempo-map editing, recording, arrangement
clips, automation and MIDI export are subsequent slices. Game-audio sample
instruments and the /s voice catalog browser remain planned.

The optional -EditingProbe setup flag installs a disposable two-client test in
the existing isolated fixture. It temporarily saves test projects; back up the
current database and profiles first. Rerun setup without that flag after QA.


## Quantized recording and song selection (package 15 / native synth API 11)

Selecting a different MIDI in either editor and pressing Play now imports and
plays that selection, including from Band. Playing the already loaded file
keeps its edited notes, patches and routing. Each asynchronous parse carries
its file, intent and session identity; changing selection cancels the old load.
Load restores the project selection. Fully converted saved songs can still play
when their original file is absent. The picker marks a different pending choice
as selected instead of claiming that it is the currently playing arrangement.

Open Piano > Record keyboard. Choose a piano clip or an already converted MIDI
part (use Edit MIDI first). The recording keyboard has 25 mouse keys; musical
typing uses Z S X D C V G B H N J M comma. Oct -/+ changes the typing range.
This first recording slice uses computer/mouse input, not an external MIDI device
or microphone. Monitoring follows the track's patch, mixer and band destination;
that physical destination must be Ready and locally loaded.

Start take while stopped gives a four-beat visual count-in, then records from
the left edge of the piano-roll view. Start take during native playback overdubs
the audible song clock without restarting it. Editable MIDI uses the saved tempo
map, and piano clips capture through the next loop boundary. The clip view must
start inside its playback loop. Play notes after the count-in/waiting indicator.
There is no audible metronome or latency calibration in this slice.

The piano-roll Snap value is frozen for the take and quantizes both onset and
gate; Off retains MIDI PPQ (or fine clip ticks). Chords, velocities and held-note
release are captured. Keep take appends the whole take as one undo action. Cancel
releases live notes and discards that take. Stop, Hide and leaving the recording
page finish the take into the current project. Save it before Finish ends the
Studio session. A failed commit retains temporary take recovery with Retry take;
Cancel discards recovery. Existing project/note limits still apply.

Saved takes use ordinary clip/edited-MIDI notes and retain the existing channel
mix and player/NPC/keyboard output. During playback, keeping a take uses the
existing scheduled native score replacement. Temporary held keys, count-in,
clipboard and recording state are not saved or restored as active input.
Native API 11 combines manual and sequenced pitch gates, preventing either
source's note-off from prematurely cutting the other; Stop/choke/track release
clear both. Manual active notes also drive held-instrument pose diagnostics.

The optional -RecordingProbe setup flag runs disposable two-client tests in the
existing isolated fixture. It creates midi/qa/recording-a.mid and recording-b.mid
(two test phrases with different pitches). Back up the DB/profiles before QA and
rerun setup without the flag for normal use. No public-server grant is added.


## New Song and full-song authoring (package 16 / native synth API 11)

Open Studio > New Song. Set tempo, meter and initial length, then Create song.
The default is eight bars of 4/4 at 120 BPM, with one empty piano part. No MIDI
file is needed. New Song preserves the physical band roster while starting fresh
notes, sounds and track routing; Undo immediately restores the previous document.
Save before Finish. This remains one current Studio project per character.

Song contains the song length, meter, inclusive From/To bar loop markers and
Song loop. Add melodic parts (keys, bass, guitar, pad) or individual drum voices
(kick, snare, closed/open hat, tom). Notes opens the existing piano roll; draw,
move, resize, copy/paste or Record keyboard. Sound and Mixer choose/edit patches;
Band routes any part to a placed keyboard or consenting player/owned NPC.
Each drum part is its own synth voice; it is edited in Notes. The existing Drums
page remains the independent step-clip overlay.

Play song plays the authored arrangement rather than the selected installed MIDI
file. Explicitly selecting a MIDI file and pressing Play still imports that file.
Creating/loading/undoing a document cancels any pending file parse or selection.
Full-song parts use saved PPQ notes immediately; Edit MIDI conversion is not
needed. Saved projects reload/play without a source file. Drum sound roles,
channel processing, patches and band destinations use the existing project data.

Songs support 1-256 bars, 40-240 BPM and meters with numerator 1-12 and denominator
2/4/8/16, subject to the existing 30-minute limit. Bar lengths, piano-roll captions
and grid, visual count-in and native score replacement follow the chosen meter.
BPM changes update the constant authored tempo map. Meter changes preserve notes'
quarter-note timing. Shortening preserves later notes; they are excluded from
playback until the song is extended. Note limits remain 4,096 per part and 8,192
full-song notes per project. Up to sixteen total tracks and eight band slots.

Song loop plays only its selected bars, with the playhead mapped to their actual
song position. Gates crossing the region edges are clipped; an existing sustained
note crossing the start is retriggered for its remaining gate. Overdub finishes
at the next region boundary and releases held notes. Quantization stays within
both bounds even when a selected region is shorter than the recording grid.
Stopped recording starts at the piano-roll view with a meter-length visual
count-in. No audible metronome or latency calibration is added.

Clip bars and Clip loop remain separate four-quarter-note clips, capped at sixteen
bars. They can overlay the song as before. Scratch songs have a constant tempo
and meter, not tempo/meter automation lanes. Arrangement clips, controller editing,
MIDI export, project library/recovery, hardware input and game-audio sampling are
still planned. The optional -CompositionProbe setup flag runs disposable native
A/B tests in the established fixture; back up current DB/profiles before QA.


## Linked clips and arrangement timeline (package 17 / native synth API 11)

In Piano, select notes and click Make clip. This moves the selected notes into a
reusable source and places it at the same song position as one undo action.
Unselected linear notes, sounds, channel processing and band routing remain.
Capturing requires a song timeline; convert imported parts with Edit MIDI first.
Drums > Capture lane can convert a step lane into an arranged song part, baking
step swing and drum gates into notes and clearing that lane's old clip overlay.
Stored later steps/notes are preserved, subject to the source-length limit.

Open Song > Arrange clips. Choose a track and a source, then click an empty bar
to place it. Drag a placement to move it by bars; drag its actual right edge to
repeat or trim it. Duplicate placement adds a linked copy immediately after it.
Pitch -/+ and Mute placement affect only that placement. Remove placement keeps
the source. Overlapping placements layer their notes. The timeline has 4/8/16-bar
views, track pages, a draggable time scrollbar and mouse-wheel time scrolling.

Edit source opens the existing piano roll. All placements on that track reference
these same saved notes; editing the source updates every linked copy, including
scheduled native score replacement during song playback. Play source auditions
just that source through the track's sound/mixer/band output. Record keyboard can
record into a shared source while stopped, with the existing visual count-in;
source length bounds the take. Stop the transport before recording a source.
Recording into a full-song linear part still supports ordinary native overdub.

+ Empty clip starts a source with one bar. Rename it in the text field (Enter or
leave the field to commit). The Source length dropdown sets its repeat period;
shortening past existing notes is rejected instead of deleting them. Delete
source also removes its placements, and Undo restores both. Source editing and
all placement changes share Studio history and Save/Load per character.

Sources keep their PPQ, velocities and note gates. Gates are clipped at the end
of a trimmed placement. Repeated sources follow the song tempo map. Existing
linear notes and independent piano/drum overlays continue to play alongside the
arrangement; authored song bounds/loop regions still decide which bars play.
Changing song length does not delete placements in later bars. Clip sources keep
their quarter-note timing when meter changes, just as linear notes do.

Bounds: eight sources and 64 placements per track, 256 placements per project;
source length at most 64 quarter notes (sixteen 4/4 bars). Full-song linear and
source notes share the existing 8192-note document budget, with 4096 per source.
Compiled arrangements are bounded to 60000 expanded notes plus the existing
shared note-rate/gate/duration validation. Invalid references, pitch overflow,
malformed bytes or oversized repeats preserve the prior document. Source notes
are stored once, not once per placement; native playback expands them off the
audio callback into the existing score format. No engine binary upgrade is
needed beyond API 11. Old projects without arrangements retain their behavior.

This first arranger has linked, track-local sources and individual bar-snapped
placements. Multi-selection, independent source copies/cross-track transfer,
source offsets, automation/controller lanes, MIDI export and native samples are
later work. The optional -ArrangementProbe setup flag runs disposable A/B tests;
back up the latest fixture DB/profiles before running it.


## Installed-game sample instruments (package 18 / native synth API 12)

Open Studio > Samples. Choose the target part, choose Voices / Effects / Music /
All, then Browse sounds. The existing searchable popup supports mouse-wheel
scrolling and a draggable scrollbar. Voice search also matches the server /s
catalog's race, collection, gender and speech type; only installed VFS files
appear. Both enabled archives and loose files are resolved by the engine.

Select a file, wait for Ready and press Audition. Start/End are seconds in the
source file: enter them and Apply trim. Excerpts are 0.01-30 seconds long, starting
within the first ten minutes. Root is the MIDI note that plays at original speed.
One-shot ignores note-off and plays to the excerpt's end; Gated follows note length
and the sound's amplitude envelope. Stop preview ends local audition. Audition
uses the instrument monitor volume and is not broadcast as chat speech.

Use sample on part changes that part's instrument while preserving its notes,
channel mixer and band output. Piano-roll notes, keyboard recording, imported MIDI
and reusable clips all use it. Sound / save preset opens the usual sound editor:
attack/release, gain, filter and insert effects still work, and Save As creates a
personal sample sound. Edit part sample copies the selected part's saved reference
into the browser for further trimming. Use synth keys selects a synthesized sound.

Save/Load stores paths, a 128-bit source-file identity, trim, root and playback
mode in the character's existing server project/preset data. Game audio never
travels with the project. Each listener resolves its own installed file; missing
or different files leave that part silent, with a local status message. Other
parts continue. Pending samples show Loading; the owner can press Play again when
ready. A listener that finishes loading during a song joins on subsequent notes.

Native decoding uses one bounded background worker and the existing FFmpeg/VFS
reader. The audio callback reads immutable 48-kHz mono PCM with independent voice
cursors and performs no file I/O, decoding or PCM allocation/reclamation. Limits:
32 cached excerpts (at most 176 MiB PCM plus bounded decode scratch), 16 queued
loads, source files at most 64 MiB, decode work limited to ten seconds per job,
and the existing 32-voice standalone / 8-voice-per-Studio-lane budgets. Typical
stereo game files are averaged to mono for physical instrument placement.

Pitch changes playback speed/duration using linear interpolation. This first pass
has no sustained sample loops, chopping, reverse, crossfades, multisample zones,
stereo sample lanes or time stretching. The file identity detects mismatches;
it is not an authentication or cryptographic integrity mechanism. Discovery is
capped at 100,000 installed sounds. Rebuild speech metadata after updating the
server catalogs with lua scripts/generate-procedural-synth-speech-catalog.lua.


## MIDI export, names and expanded editing (package 19 / native synth API 13)

Use **Export MIDI** in the Studio header to write a Standard MIDI format-1 file.
It exports the complete song, including linear notes, repeated/transposed/unmuted
linked clips, velocities, note lengths, tempo changes and authored meter. A project
containing only the older piano/drum patterns exports one active pattern cycle.
An enabled song-loop range does not crop the export. Unedited imported parts still
require their original MIDI source. Export does not stop playback or alter the song.

The result appears immediately in the MIDI song picker and is available after
reconnecting. The status message gives its full local path: studio-midi/ beside
this character's config/player_storage.bin, under the server/account/character
profile. Each export gets a new filename; earlier files are preserved. Files stay
on this computer, outside the server database. Move/copy them normally to use in
another DAW. The folder holds at most 128 exports; move older files out when full.

MIDI carries notes, tempo, names and supported original GM program hints. Your
synth patches, sample audio/settings, effects, mixer and band routes remain in the
saved Studio project. Opening exported MIDI elsewhere will use that application's
instruments. This is MIDI export, not rendered audio export. Limits: 29,000 expanded
notes and 512 KiB, plus existing playback density/duration limits. Sixteen melodic
parts use MIDI Port metadata for the final part; percussion uses MIDI channel 10.
The current importer preserves tempo but does not apply time-signature metadata.

Choose **Rename** beside a Song part or on Piano, or select a Mixer part and press
**Rename track**. Enter up to 48 bytes and use **Apply name** (or Enter); Cancel /
Escape discards the draft. Names appear across views, support Undo/Redo, save with
the project, and become MIDI track names on export. Notes, samples and routing stay
attached to the same part. Reimported names retain the usual channel/pitch suffixes.

On Drums, select a source bar and use **Duplicate to next bar**. It copies all drum
lanes, including lanes on the other page, with their velocities and rests. It
replaces the next bar, selects that bar, and grows the active clip length when
needed, up to 16 bars. Undo restores the entire operation, including clip length.
Melodic notes and reusable arrangement clips are separate from this pattern copy.

Fullscreen and window resizing now give Studio an actual larger canvas. Piano
uses the additional width for more time and the height for more pitches, retaining
readable controls at the chosen Scale. Drum steps spread across the width. Headers
stay at the edges; other Studio page bodies stay centered. Restore returns to the
previous window geometry. The Synth sound editor retains its existing fixed layout.

For disposable two-client export/rename/duplicate-bar QA use setup's -ExportProbe;
back up the latest fixture database/profiles first. Setup without that flag restores
normal interactive mode. It never needs a second fixture or a different port.


## Focused piano editor and mouse controls (package 20)

On Piano, press **Expand editor** to fill the game viewport with the piano editor.
It removes the main Studio header, retains transport, Undo/Redo and piano tools,
and uses the extra height for more pitch rows. **Escape** or **Back to Piano [Esc]**
returns to the normal Piano page, preserving the prior Studio window/fullscreen
geometry and musical document. The monitor toolbar also provides Back to Piano.
Leaving Piano for another page exits the focused view.

Right-click an editable note to delete only that note, even when other notes are
selected. Undo restores it. Unconverted imported MIDI stays read-only. Right-click
empty grid space does nothing; it no longer closes Studio via the inventory toggle.
Studio releases its UI-control override on Hide/Finish so normal gameplay bindings
resume. Escape in the normal Studio view still hides it; F8 reopens it.

Fullscreen Mixer and other centered page containers no longer intercept header
clicks. Tabs and header actions stay above the page body. Use setup -PianoProbe
for a disposable two-note visual test without saving its generated song; restore
the latest fixture state and rerun setup without that flag after QA.


## Named project library and recovery (package 21)

Click **Projects** in the Studio header (replaces the former Load button). Each
character has up to 16 named Studio projects in the server database. Choose a name
in the searchable picker and press **Open**; selecting a name alone does not load it.
Your former single project is copied into the library automatically on first use.
The original legacy project row remains intact. Sound presets have their own list.

**Save** / **Save current** updates the currently opened named project; an unsaved
new document becomes a new entry. **Save As new** opens a name field and creates
an independent copy after **Create project copy**. To rename an existing entry,
select it, edit the name field below the picker and press **Rename project**.
**Delete project** requires **Confirm delete**; Cancel delete preserves the entry.
Deleting the active named entry keeps the open document as an unsaved copy.
Project names allow 1-64 bytes. Names may repeat; IDs distinguish picker entries.

Every 30 seconds, dirty projects produce a server recovery snapshot, including
when the editor is hidden. Autosave never replaces a named save, changes the score
or clears the unsaved indicator. The latest snapshot of each draft is updated;
only the three most recently updated drafts are retained. These snapshots may
predate a later manual save. An unfinished take must first be kept or cancelled.
At most the changes since the last acknowledged snapshot can be lost on a crash.
Recovery cannot write while disconnected; this is not an offline backup system.

Open **Projects** (or Refresh) to see recovery snapshots. **Restore draft** loads
one as an unsaved copy. Save As gives it a named library entry. Recovery includes
notes, sources/placements, sound/sample references, mixer/effects and band routes;
original imported MIDI and installed sample files are still needed where referenced.
Game audio is not copied into server storage, and MIDI exports still stay local.

Creating/importing another song, opening/restoring a document, Finish and keyboard
pickup protect unsaved work. Choose **Save and continue**, **Keep recovery and
continue**, or **Cancel**. Continuation waits for the server acknowledgement; a
failed/timed-out request retains the edits. Changes made during a pending save
remain dirty. A delayed Open response cannot overwrite newly edited music. Hide
and Escape keep the current draft/session and do not require a save choice.

The library and recovery use separate versioned character-storage rows. Stale
project revisions, unsupported stored versions and malformed documents are
rejected without replacing those rows. Projects are private to the authenticated
character, not tied to a particular keyboard or shared with listening band members.

Optional setup -LibraryProbe exercises Save/Save As/rename/delete, autosave,
guarded switching, recovery, observer isolation and restart persistence in the
usual fixture. Back up its latest DB/profiles before QA; normal setup disables it.


## Automation and MIDI controllers (package 22 / native synth API 14)

Open **Auto**, choose a part, then choose a parameter from the searchable picker.
All 55 synth parameters have lanes, including sample gain/filter/envelope settings
where applicable. Performance lanes are pitchBend (fixed +/-2 semitones), modulation
(CC1, independent 6 Hz vibrato), expression (CC11), midiVolume (CC7), pedal (CC64)
and program (zero-based 0-127). Expression and MIDI volume multiply the signal;
they do not overwrite the patch volume, track fader or local monitor setting.

- Click the graph to add a point. Drag its square to move it; right-click it to
  delete. Editing commits on release and supports Undo/Redo. The graph expands
  with the Studio window/fullscreen view.
- Linear/Step controls the interpolation leaving a point. Switches, instrument
  types and programs always step. Select a point, choose a value/time and use
  Add / update point; a different time adds another point. Delete selected removes
  that point. Values are in native parameter units; time is in quarter notes.
- Navigate with < time / time > and the one-to-sixteen 4/4-bar view picker. This
  first graph uses quarter-note timing even when the song has another meter.
  Mouse edits and captured slider changes snap to 1/64 notes. Point times imported
  from MIDI retain source PPQ timing.
- Play song/clips, choose Write while playing, and move the Auto value slider to
  capture changes at the native audible playhead. End write commits the take as
  one Undo action and queues one bar-boundary score replacement. The pass is
  heard after that replacement; this is curve capture, not live hardware MIDI
  monitoring. Stopping, changing pages/parts/parameters or saving ends the write.
  Autosave waits until a write finishes.
- Import MIDI controls explicitly replaces the selected part's supported MIDI
  lanes while preserving its synth-parameter curves. Existing projects keep their
  prior playback unless controls are imported. Channel controls include setup
  tracks; reset-all-controllers resets the supported performance lanes.
- Import controls before converting an original MIDI part if you want editable
  pedal timing: conversion then retains raw gates and the native pedal supplies
  sustain. Already edited notes keep their authored gates; importing controllers
  never rewrites those notes or shortens previously baked sustain durations.
- Follow programs is off by default. Turn it on to map program changes to the
  selected whole-song sound set's instrument families (Custom uses Balanced).
  These are the existing synth patches, not 128 sampled GM instruments. Explicit
  parameter curves override program snapshots. Sample parts keep their assigned
  sample and cannot enable program following; assigning a sample turns it off.

Curves save with each track in named projects/recovery snapshots, keeping the
existing character privacy and band output assignments. Notes, controller points
and program snapshots share the immutable native score and spatial band routing.
Audio-thread interpolation does not depend on Lua frame rate. Seek/late join,
loop/crop and live replacements chase curve values; Stop/natural completion
release deferred pedal notes and restore the editable/manual patch.

Budgets: 1,024 authored points per lane, 8,192 per project, and 8,192 compiled
control records in addition to the existing 60,000-note budget. A followed program
expands to 55 bounded patch records, so program-heavy files can reach the compiled
budget sooner. Invalid/oversized plans fail explicitly before playback.
Automation is track/song-relative; source-clip audition omits song automation.
Mixer/return automation, controller learn, external MIDI devices, variable bend
ranges and additional CC/RPN mappings remain follow-ups.

MIDI export retains supported controller/program lanes and samples linear MIDI
ramps every 1/64 note. Synth-parameter curves and sound patches stay in the Studio
project because ordinary SMF has no portable representation for those parameters.
Export still enforces its existing note/file/event budgets.

The larger Lua package also exposed socket send-buffer backpressure during
bootstrap. The server now queues bounded batches and retries refused sends, keeping
all source chunks ahead of the completion marker and character list. This fixes
package downloads without changing the multiplayer wire protocol.


## Tempo and meter maps (package 23 / native synth API 14)

Open Song -> Timing map. Choose Position by bar, or enter the zero-based quarter
note position. Set tempo adds/replaces a BPM event; Set meter adds/replaces a time
signature. The searchable Tempo points and Meter points lists select saved events
for editing/removal and fill the local tempo/meter controls. The initial effective
point cannot be removed. Applying a timing edit stops playback; press Play song
to restart. Undo/Redo restores the complete map. The main BPM control changes only
the initial tempo and preserves later changes.

Piano bar captions/lines, Arrange labels/bar snapping, song length/loop markers,
transport bar/meter/BPM and stopped-recording count-in follow the map. Meter changes
start a new bar; a change inside a bar truncates that previous bar. Notes, linked
sources/placements and automation retain their quarter-note positions; this is
not an audio time-stretch or automatic musical re-quantization. Clip source and
legacy drum/piano pattern lengths remain in quarter-note/16-step units; their
independent clip playback does not use the song map. The piano zoom caption uses
quarter notes because the number of visible bars can change as you pan.

Maps save in the existing private character project/library/recovery database.
Shortening a song retains later notes and map points for re-extension. MIDI import
reads time-signature metadata along with tempo; MIDI export writes the conductor
map through the exported song end. Complete converted/created parts can play
without their source file; unconverted source parts still need the original MIDI.
Live note/automation edits use actual tempo/meter-derived bar frames for native
replacement; a finite song too near its end keeps the previous playing score and
asks for a restart. Older clip clients retain their fixed-bar fallback.

Limits: 1,024 tempo points, 128 explicit meter changes, 1-32 beats per meter with
power-of-two denominators 1-64, 40-240 BPM for authored changes, 256 authored bars,
4,096 playback bar intervals and 30 minutes. Imported MIDI tempos retain their
original values. Future points must also stay within time/event budgets. Unsupported
maps fail without replacing the current song. Tempo events are stepped; tempo
ramps, metronome/count-in preferences and hardware MIDI input remain follow-ups.


## Arrangement selection, variations and source offsets (package 24 / API 14)

Open Song -> Arrange clips. Click a placement to select it; Shift-click adds or
removes placements on other tracks. Drag a selected body to move the selected
group in time. The same quarter-note displacement applies to every member, so
relative timing survives mixed meters; the grabbed/primary placement supplies the
bar nudge. Movement clamps together at the song origin. Right-edge dragging still
resizes only that placement. Selection is transient and clears on document/history
replacement and index-changing deletion, without altering musical data.

Selection / Tools provides Select all (both track pages), Clear, and one-bar left/
right moves. Ctrl+A selects all, Ctrl+D duplicates the selection, Delete removes
it, Left/Right nudges time and Up/Down transposes. Duplicate placement, Remove
placement, Pitch +/- and Mute placement apply to the whole selection. Duplicates
keep linked sources and appear after the entire selected span, retaining spacing.
Each group operation validates the complete project and commits as one Undo step;
capacity, pitch/time overflow and active-take failures retain the previous project.

Make unique creates a separate source for EACH selected placement, so editing a
variation in the Piano editor no longer changes its original linked copies. It
needs one free source slot per selected placement and shares the existing saved-
note budget. Copy source to selects another edited song part and copies the source
into that track's library as an independent snapshot. Then click an empty bar to
place it. The destination keeps its own sound, sample, automation, mixer and band
output. This copies note data; it does not move whole placements vertically or
create a link between different tracks. Convert unedited MIDI parts before using
them as destinations. Sources remain capped at 8 per track.

Source offset (quarters) changes where the PRIMARY placement starts within its
source, without moving the placement or changing its duration. It wraps through
that source, chases a note held at the offset with its remaining gate, and crops
at the placement end. Zero preserves the previous behavior. This is a MIDI phrase
phase control; audio sample trim remains in Samples. Offsets must stay below the
source length, so shortening a source past an existing offset is rejected.
Offsets/unique sources save in projects, named library saves and recovery; MIDI
export flattens them through the same expansion as native playback. Offset and
group edits during song playback queue the existing native bar-boundary replacement.
Legacy placements migrate to offset zero. Native synth API stays at 14.

## Recording setup and Windows MIDI (package 25 / native synth API 15)

Open Piano -> Record keyboard -> Recording setup. Choose 0, 1, 2 or 4 bars of
count-in and optionally enable Metronome with its own click level. The default is
one visual count-in bar with the click off. The native Studio clock now drives
stopped takes as well as audible clicks; count-in follows the starting meter and
tempo. Playback clicks follow the saved tempo/meter map and loop region. They
are local monitor audio, absent from the song, exported MIDI and band network.
Existing Studio monitor volume also controls this audio.

Input compensation shifts newly recorded timestamps before grid quantization;
positive milliseconds move late input earlier. It does not delay live monitoring
or change existing notes. The setting ranges from -250 to +250 ms and freezes for
the duration of a take. Start tap calibration, listen to the 120 BPM click, then
tap the Tap button or Space on successive beats. The first two beats are ignored.
Apply timing requires at least eight accepted taps and a median absolute
deviation no greater than 40 ms. The estimate measures your tapping bias plus
input/output delay; it is not automatic hardware round-trip latency measurement.

On Windows, Refresh the MIDI input list, choose a device and Connect. Select All
channels or one channel. Notes, velocity, velocity-zero note-off and sustain feed
the existing keyboard monitoring and quantized take, using native event ages so
frame polling delay is not added to capture timing. Input stays connected across all visible Studio and Synth pages. Hide/Finish
releases notes and disconnects the device; reconnect explicitly after returning. Keep/Cancel,
Undo, project saving and physical band outputs use the existing recording path.
One MIDI input is permitted per client process. Nothing connects automatically.

Count-in, click enable/level, input compensation and channel filter are local
character-profile preferences, not server musical project data. They persist
when the client exits normally; forcibly terminating the process can skip the
engine's player-storage write. Device handles, pressed keys, pedal state and
calibration sessions never persist.

The WinMM callback only copies short messages into a bounded 1,024-event queue.
Overflow, driver error, disconnect or stale input releases held notes and keeps
a partial take where possible. No audio decoding, Lua, network or disk work runs
in that callback. A driver that cannot close safely requires a client restart.
Non-Windows builds retain recording/click tools but report hardware input as
unavailable. MIDI controller/program/bend capture, clock/transport messages,
shared-source playback overdub and additional record modes remain follow-ups.
Native clock duration stays at 30 minutes including count-in; click plans allow
at most 4,096 bars and thin pulses closer than 50 ms at extreme tempos/meters.

## FETCHER STUDIO branding (package 26 / native synth API 15)

The Synth editor, Studio header and fullscreen title now display FETCHER STUDIO.
Saved project/preset IDs, package identity and local preference sections retain
their existing names so existing data remains compatible.

## MIDI playing across editors (package 27 / native synth API 15)

Connect the keyboard once under Piano -> Record keyboard -> Recording setup.
Return to Piano, Drums, Mixer or another Studio page to play the selected track;
click a drum lane name to select that lane. Drums uses that lane's current sound,
with the played MIDI note supplying pitch; this is not a multi-lane GM drum map.
Synth plays the track sound being edited, or the manual instrument when opened
without a track. Changing the selected track/editor releases old hardware gates
without closing the MIDI device. Velocity, channel filtering and sustain keep
their existing behavior. Playing alone does not paint notes or modify the song;
Start take explicitly arms capture. Calibration uses incoming keys as timing taps.
Hide/Escape/F8, Finish and disconnect release held notes and close MIDI input.

## Larger installed MIDI libraries (package 28 / native synth API 15)

The song picker discovers up to 1,024 installed MIDI files, plus local exports.
The scrollable/filterable picker retains its existing behavior. Per-file import
limits are unchanged. User-provided MIDI archives remain in the local test
fixture; they are not added to the source repository or redistributed.
