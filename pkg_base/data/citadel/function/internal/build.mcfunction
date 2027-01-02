# as + at the origin marker
tag @s add citadel_origin
forceload add ~-3 ~-3 ~57 ~57
# clear 61x70x61 (footprint + 3, floor level .. top + 5) in <= 32768-block slabs
fill ~-3 ~-1 ~-3 ~57 ~6 ~57 minecraft:air
fill ~-3 ~7 ~-3 ~57 ~14 ~57 minecraft:air
fill ~-3 ~15 ~-3 ~57 ~22 ~57 minecraft:air
fill ~-3 ~23 ~-3 ~57 ~30 ~57 minecraft:air
fill ~-3 ~31 ~-3 ~57 ~38 ~57 minecraft:air
fill ~-3 ~39 ~-3 ~57 ~46 ~57 minecraft:air
fill ~-3 ~47 ~-3 ~57 ~54 ~57 minecraft:air
fill ~-3 ~55 ~-3 ~57 ~62 ~57 minecraft:air
fill ~-3 ~63 ~-3 ~57 ~68 ~57 minecraft:air
# floor layer
fill ~-3 ~-1 ~-3 ~57 ~-1 ~57 minecraft:polished_blackstone_bricks
# the build
place template citadel:part_0 ~ ~ ~
place template citadel:part_1 ~ ~ ~32
place template citadel:part_2 ~32 ~ ~
place template citadel:part_3 ~32 ~ ~32
data modify storage citadel:data spawn.dim set value "minecraft:overworld"
execute if dimension minecraft:the_nether run data modify storage citadel:data spawn.dim set value "minecraft:the_nether"
execute if dimension minecraft:the_end run data modify storage citadel:data spawn.dim set value "minecraft:the_end"
execute positioned ~27.5 ~1 ~1.5 summon marker run function citadel:internal/save_spawn
execute positioned ~27.5 ~1 ~1.5 run tp @p ~ ~ ~ 0 -33.2
tellraw @a [{"text":"[Crimson Citadel] ","color":"gold","bold":true},{"text":"Built! Welcome home. ","color":"yellow"},{"text":"[Teleport here again]","color":"aqua","underlined":true,"click_event":{"action":"run_command","command":"/function citadel:tp"},"hover_event":{"action":"show_text","value":"/function citadel:tp"}}]
forceload remove ~-3 ~-3 ~57 ~57
kill @s
