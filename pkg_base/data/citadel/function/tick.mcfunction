# a player joined for the first time (no tag) or rejoined (leave_game stat went up)
execute as @a[tag=!citadel_seen] at @s if loaded ~ ~ ~ run function citadel:internal/on_join
execute as @a[scores={citadel_leave=1..}] at @s if loaded ~ ~ ~ run function citadel:internal/on_join
