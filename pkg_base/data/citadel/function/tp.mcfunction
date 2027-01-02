# /function citadel:tp - teleport to the last placed Crimson Citadel
execute unless data storage citadel:data spawn.x run return run tellraw @s [{"text":"[Crimson Citadel] ","color":"gold","bold":true},{"text":"nothing placed yet - use /function citadel:place","color":"red"}]
function citadel:internal/tp_m with storage citadel:data spawn
