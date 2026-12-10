# DaBag

A bag window for **WoW: Forever** (client 1.60.1, interface 16001) that sorts your bags by category when you press **Sort**.

## Install

1. Copy the `DaBag` folder into your Forever client's `Interface\AddOns` folder (the same place Bagnon is installed).
2. Disable Bagnon on the character select screen (AddOns button). Two bag addons will fight over the B key.
3. Log in and press **B**.

## Launch and go

Press **B**, then **Sort**. Items are laid out from the first backpack slot onward, grouped in this order:

Gear > Potions & Food > Trade Goods > Quest Items > your own categories > Other > Junk

Empty slots end up at the end. Nothing moves until you press Sort.

## Views

| Button | Shows |
|---|---|
| All | Every slot in one grid |
| Bags | One section per bag |
| Categories | Items grouped by category, wherever they are stored |
| Show bank | The saved copy of your bank, in any of the three views |

## Good to know

- **Sorting is manual only:** press **Sort** or type `/dab sort`. Looting never triggers it.
- **Bank:** open your bank once; after that it is viewable anywhere. It is view-only. Use the normal bank window to move bank items.
- **Wrong category?** Alt+left-click an item and choose where it belongs. You can create your own categories there too.
- Quivers, profession bags, the reagent bag and the keyring are shown but never sorted.
- Options: columns, window size, delete categories, view another character's bank.
- Commands: `/dab`, `/dab sort`, `/dab bank`, `/dab reset`.
