execute store result score @s c run data get entity @s Item.count
scoreboard players operation #v4 c += @s c
execute if items entity @s contents crimson_roots run scoreboard players operation #r4 c += @s c
kill @s
