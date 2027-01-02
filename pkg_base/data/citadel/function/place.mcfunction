# /function citadel:place - builds Crimson Citadel with its corner 4 blocks east of you (floor = your feet) and teleports you in
execute unless entity @s run return run tellraw @a [{"text":"[Crimson Citadel] ","color":"gold","bold":true},{"text":"run this as a player, or: /execute positioned <x> <y> <z> run function citadel:place_at_here","color":"red"}]
execute at @s align xyz positioned ~4 ~ ~ run function citadel:place_at_here
