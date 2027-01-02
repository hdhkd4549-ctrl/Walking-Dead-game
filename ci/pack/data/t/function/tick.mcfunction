scoreboard players add #t c 1
execute if score #t c matches 1 run item replace block -3 -15 3 container.0 with bone_block 64
execute if score #t c matches 42 run setblock 2 -59 -5 redstone_block
execute if score #t c matches 84.. run setblock 2 -59 -5 air
execute if score #t c matches 84.. run scoreboard players set #t c 0
execute as @e[type=item,x=5,y=-58,z=5,dx=0,dy=4,dz=0] run function t:count
