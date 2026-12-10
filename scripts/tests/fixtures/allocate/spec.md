# Feature specification: Research image and actual consumer revision evidence

Authority: [#23](https://github.com/dzackgarza/sage/issues/23), source revision `954defbe46efcd096167c1494fd25865482f047e`, issue updated 2026-12-05T13:31:53Z. The original issue retains its complete acceptance.

#23 and absorbed #43 require a full develop image build publishing the shared Lean project and all required research-repository Lake packages, and successful consumer jobs on that published image.

- FR-001: Reuse identical pinned package revisions in the shared package store instead of failing duplicate checkout.
- FR-002: The actual root-container consumer reads the installed sage-extensions checkout's revision; timed stages name the actual consumed source revision.
- FR-003: Full required image publication and all consumer jobs pass, with actual source/image/consumer revision evidence. The image source revision and a subsequently checked-out consumer revision are distinct facts.

Preserve original issue acceptance. A local ownership emulation, a source patch or a green job without required revision attribution does not establish the complete result.
