---
name: roblox-release-check
description: Pre-publish checklist for a Roblox game in this workspace. Covers Robux pass IDs, Studio-only test code, IP/moderation risks, DataStore safety, remote validation and a final error-free playtest. Use before the user publishes or updates a game on Roblox.
---

# Release check

Go through each item for `games/<Name>` and report pass, fail or needs-user. Delegate items 2 and 4 to `luau-reviewer` (Sonnet), item 7 to `roblox-playtester` (Sonnet), and the grep-only checks to `build-runner` or `Explore` (Haiku). Do NOT publish. Publishing is the user's action.

1. **Monetization.**
   - Every `GamePassId` / developer product ID in `Config.lua` is non-zero.
   - Prices match what the user set on the Creator Dashboard (ask them).
   - Purchase handling uses `UserOwnsGamePassAsync` / `PromptGamePassPurchaseFinished` (passes) or `ProcessReceipt` (products).
2. **Test-only code.** Every free unlock, money cheat or debug command is behind `RunService:IsStudio()`. Grep for `TestBuyPass`, `IsStudio`, `[TEST]`, and hard-coded money.
3. **IP and moderation.**
   - No real brands, franchise characters or real-person names in names, descriptions, UI or models.
   - Nothing that breaks Roblox's Community Standards (e.g. realistic gore).
   - Military themes stay cartoonish.
4. **Remote security.** For every RemoteEvent/RemoteFunction handler:
   - argument types are checked
   - the player owns what they act on
   - costs are checked server-side
   - no value from the client is trusted for money, damage or unlocks.
   Run the `luau-reviewer` agent on the server script.
5. **Data.** DataStore calls are wrapped in `pcall`; there's a save on `PlayerRemoving` and `BindToClose`; the data key and store name are versioned (e.g. `_v1`).
6. **Performance.** Part counts per arena or map are reasonable, nothing creates parts every frame without cleanup (Debris), and Heartbeat loops do no unbounded work.
7. **Playtest.** A full `/roblox-playtest` run with no errors in Output, including the end-of-game screen and returning to the lobby.
8. **Needs the user (list for them).**
   - Game icon and thumbnails
   - Description and genre
   - Age-rating questionnaire (Experience Questionnaire)
   - "Enable Studio Access to API Services"
   - Allow HTTP Requests, only if needed.
