# FlareUI - Aura enhancement

Requires FlareUI and the WoW Forever client. In **Edit Mode**, select the FlareUI target frame and open **Auras**. The **My Debuff Size (%)** slider sits beside Debuff Size and ranges from 50% to 150%. The percentage is relative to the target frame's FlareUI Debuff Size. The setting is shared by your characters and defaults to 140%.

![Aura Enhancement ingame look](git/ingame.jpg)

In the target frame's **Aura Enhancements** Edit Mode section, **Show Only Timers on My Debuffs** hides timer text on debuffs that are not yours while leaving their cooldown swipe unchanged. It is on by default and shared by your characters.

![Aura Enhancement settings](git/settings.png)

The same section contains **Dim Other Debuffs**, which darkens the icons of target debuffs that are not yours. It is off by default and shared by your characters, and **My Debuff Size (%)** controls the size of your debuff icons.

This affects debuffs on FlareUI's target frame, not nameplates or other frames. Your debuffs include those Blizzard attributes to your pet or vehicle. FlareUI's placement, styling, hide/show rules, and Only My Debuffs setting remain in effect. Changes made in combat are applied after combat. If Blizzard locks existing aura buttons in an instance, their appearance may not update until the restrictions lift or the UI is reloaded.

When the size is not 100%, Show Only Timers on My Debuffs is enabled, or Dim Other Debuffs is enabled, Blizzard's aura containers need separate groups for your debuffs and everyone else's. Your debuffs appear first within each FlareUI debuff group, and the Debuff Amount limit applies to each group separately. Edit Mode shows FlareUI's original samples; inspect a target outside Edit Mode to see the enhancements. At 100% with both checkboxes off, FlareUI's original grouping and limit are restored.

This addon relies on FlareUI's internal aura interfaces, so a future FlareUI update may require an update to this addon. No FlareUI files are modified.
P
