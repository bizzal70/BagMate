# BagMate

Bank window for WoW Forever (1.60.x, Retail API; never Classic's). Started 2026-12-02 at the user's request: MailMate's treatment for the bank, with every bank feature of the game, JunkMate (Tidy up) and AltGlance (what each character keeps, the crafting plan). The test recorder (Debug.lua, tools/state.py) is on the branch `test-recorder`; `tests/run.py` fails when any of it is here. A `v*` tag uploads to CurseForge.

- No local `.git` in Projects; throwaway clones. `python tests/run.py` (lupa).
- `Core` settings/look, `Chars` characters and their banks, `Materials` kinds/kept/plan, `Bank` engine (read, move), `House` the window shell (from MailMate), `HouseBank/Deposit/Tidy/Slots/Alts` the tabs.
- Forever's bank is Blizzard_UIPanels_Game/Camelot/BankFrame.lua over Mainline/BankFrameTemplates.lua (branch `forever` of Gethe/wow-ui-source). Container 6 is the bank itself, 7 and on are the bags in slots 2 and on; the bags themselves are items in container -2 (Characterbanktab), slot = bag number.
- The game's BankFrame stays open, scaled to nothing. Never hook or call it. No secure frame may be a child of, or anchored to, the window.
- `UseContainerItem` moves a stack only while the bank is open; with it closed it would USE the thing. Always check `ns.CanMove()` right before it.
- Buying a slot: `BankPanelPurchaseButtonScriptTemplate` with `overrideBankType`, so the game asks and buys.
- JunkMate gives `JunkMate_BankTidy`, `JunkMate_RunBankTidy`, `JunkMate_BankBusy`, `JunkMate_KeepInBags`.
