# as/at a player who just joined
execute store success score #new citadel_state if entity @s[tag=!citadel_seen]
tag @s add citadel_seen
scoreboard players reset @s citadel_leave
scoreboard players set #auto citadel_state 0
# auto-build once per world, only in a Classic Superflat world (dirt at y=-63)
execute unless score #placed citadel_state matches 1.. if block ~ -63 ~ minecraft:dirt run scoreboard players set #auto citadel_state 1
execute if score #auto citadel_state matches 1 run function citadel:internal/first_join
execute if score #auto citadel_state matches 0 if score #new citadel_state matches 1 run tellraw @s [{"text":"[Crimson Citadel] ","color":"gold","bold":true},{"text":"installed. ","color":"yellow"},{"text":"/function citadel:help","color":"aqua"},{"text":" for commands.","color":"yellow"}]
