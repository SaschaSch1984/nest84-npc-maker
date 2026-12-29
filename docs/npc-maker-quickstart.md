# NPC Maker · From the courtyard to your first character

**0.6.1 RC1 · Godot 4.8 Standard · English**

Follow Jule on her morning rounds, give Linn a trade, then turn Alva into an arctic fox and save her as a reusable Godot scene. The yard and the character editor are separate examples. Editing Alva leaves Jule and Linn in the yard.

[Watch the 84-second walkthrough](../media/en/npc-maker-en.mp4) · [English captions](../media/en/npc-maker-en.vtt)

## 1. Start the courtyard

Extract the [pinned source ZIP](https://codeload.github.com/SaschaSch1984/nest84-npc-maker/zip/bbf503694e493b623787b5db24bb9c2851077cc3) into a fresh, writable folder. In the Godot Project Manager, choose **Import**, select `project.godot` and open the project. Press **F5**. Give the first 14 models a moment to appear.

To match these screenshots on a German system, run `godot --language en --path .` from the project directory if Godot is on your path. Some names, occupations and number formats retain their source spelling.

![Morning in the courtyard with Jule by the sheep, a grain field on the left and the storehouse readout below.](../media/en/01-yard.jpg)

## 2. Follow Jule and choose a trade for Linn

Jule is selected at the start. Use **Follow** or **F** to move closer, then **Details** or **I** to see who lives with her and what she is doing. **Tab** cycles through the residents. The lower right shows recent transactions for the whole yard.

![Jule herding sheep with her household, reason for working and personal receipts on the left.](../media/en/02-household.jpg)

After about 12 seconds at 1×, a banner asks about **Linn**, even if you are following Jule. Press **3** for Farming in this example. Choose **Save**, let the clock advance, then choose **Load** to return to the saved time. The yard has one local snapshot slot.

![The banner offers Linn Baking, Forestry and Farming while Jule remains selected in the yard.](../media/en/03-training.jpg)

## 3. Meet Alva in the workshop

Choose **Workshop** at the top right. This pauses the yard. With seed **84**, the preview opens on Alva Felsufer. If you have tried another seed, type `84` and choose **Load** next to the seed. Loading a seed replaces unsaved edits. Drag the model to rotate, use the wheel to zoom and press **F** to recenter.

![Alva Felsufer in travel clothes, with the seed at the top, profile on the left and appearance on the right.](../media/en/04-workshop.jpg)

## 4. Change her look and decisions

Set **Hairstyle** to **Braid**, **Clothing** to **Doublet** and **Cloth** to teal (`#236D79`). Move **Curiosity** to **82** and **Role share** to **60%**. The second slider controls how much of her regular decision-making follows her role. The remaining share allows for personal interests.

![Alva wears a teal doublet. The left slider shows a 60 percent role share and Curiosity reads 82 on the right.](../media/en/05-traits.jpg)

## 5. Compare the same walk at two detail levels

Choose **Foxfolk** under **Species**, then **Arctic fox** and **Cold** on the right. Select **Walk** below the preview and rotate Alva to see the tail in motion.

![The arctic fox variant walking in cold-weather clothing, with Near selected below the preview.](../media/en/06-foxfolk.jpg)

Switch **Details** from **Near** to **Far**. Check the triangle count below the model. For this outfit the count drops from 23,314 to 3,536. Other profiles can give different results.

![The same walking profile in Far mode with 3,536 triangles and LOD 1 in the status line.](../media/en/07-far.jpg)

## 6. Export one model and open it again

Return to **Near** and choose **Export profile**. **Folder** opens the new export directory under `user://exports/`. Keep `model.scn` for the 3D scene and `population.json` for further editing. The export also contains a CSV, a Godot resource and a manifest. **Seed batch** generates fresh profiles from the seed and omits your manual edits.

![Confirmation that the near model and its profile were saved, with Export profile at the lower right.](../media/en/08-export.jpg)

Try **Deer** and **Graze**. Now choose **Open profile** and select the exported single-profile `population.json`. Alva should return with her braid, teal clothing and edited sliders. Choose **Yard** to resume the simulation.

![A deer grazing on the preview stand with animal age and coat controls visible on the right.](../media/en/09-deer.jpg)

## 7. Run the group scene separately

Stop the running project. In Godot, open `crowd/studio.tscn` and press **F6** to run that scene, or run `godot --language en --path . res://crowd/studio.tscn`. In this build, opening **Group** through the yard workshop can leave the courtyard visible behind the models. The separate scene gives you a clear view.

Press **2** to walk, **3** to run and **0** for automatic motion. The example holds 5,000 people and three animal records. At most 24 models are active at once. The scene's header still reads “0.6” in this 0.6.1 RC1 build.

![Separate group scene with 21 of 24 slots active, including five near models and sixteen far models.](../media/en/10-group.jpg)

### How actions are chosen

The default yard runs offline with the built-in GDScript selector. It also serves as the fallback when the optional provider is unavailable. The [LimboAI guide](LIMBOAI.md) explains how to check which provider actually ran. Thanks to Serhii Snitsaruk and the [LimboAI contributors](https://github.com/limbonaut/limboai) for their work on behavior trees and state machines.
