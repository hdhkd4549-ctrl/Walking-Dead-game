scoreboard players set #placed citadel_state 1
execute store result storage citadel:data auto.x int 1 run data get entity @s Pos[0]
execute store result storage citadel:data auto.z int 1 run data get entity @s Pos[2]
schedule function citadel:internal/auto_build 60t replace
tellraw @a [{"text":"[Crimson Citadel] ","color":"gold","bold":true},{"text":"Superflat world detected - building your base in 3 seconds...","color":"yellow"}]
