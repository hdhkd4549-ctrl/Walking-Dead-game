scoreboard players add #t c 1
execute if score #t c matches 42 run function t:on
execute if score #t c matches 84.. run function t:off
execute if score #t c matches 84.. run scoreboard players set #t c 0
execute as @e[type=item,x=5,y=-58,z=5,dx=0,dy=5,dz=0] run function t:count0
execute as @e[type=item,x=17,y=-58,z=5,dx=0,dy=5,dz=0] run function t:count1
execute as @e[type=item,x=29,y=-58,z=5,dx=0,dy=5,dz=0] run function t:count2
execute as @e[type=item,x=41,y=-58,z=5,dx=0,dy=5,dz=0] run function t:count3
execute as @e[type=item,x=53,y=-58,z=5,dx=0,dy=5,dz=0] run function t:count4
execute as @e[type=item,x=65,y=-58,z=5,dx=0,dy=5,dz=0] run function t:count5
execute as @e[type=item,x=77,y=-58,z=5,dx=0,dy=5,dz=0] run function t:count6
