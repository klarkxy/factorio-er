"""All masks share one flange and bearing height. No drawn-through sockets."""
from math import pi, tau, sin, cos
from works_kit import (INK, STEEL, IRON, BRIGHT, SAFFRON, TEAL, CU, GOLD,
                       assembly, Part, cog, angles, rigid)
from ports import add_boundary_flange_port


def drive(body, motion, mask):
    straight = mask in (5,10)
    if straight:
        # A continuous fluted rod turns inside a pair of fixed end bearings.
        position = (0,0,.24)
        if mask == 10:
            pivot = assembly(motion,position)
        else:
            pivot = assembly(motion,position,turn=(0,0,pi/2))
        roll = assembly(pivot)
        with Part(roll,.003) as p:
            p.rod((-.36,0,0),(.36,0,0),.118,STEEL)
            for j,a in enumerate(angles(4)):
                p.block((0,.111*cos(a),.111*sin(a)),(.538,.022,.078),
                        BRIGHT if j%2 else INK,(a,0,0))
            for x in (-.154,.117):
                p.rod((x,0,0),(x+.042,0,0),.129,GOLD)
            p.rod((-.079,0,0),(.079,0,0),.144,SAFFRON,seg=6)
            for a in angles(4):
                p.block((0,.143*cos(a),.143*sin(a)),(.155,.022,.099),INK,(a,0,0))
        sides = (1,3) if mask==10 else (0,2)
        with Part(assembly(body,turn=(0,0,pi/2 if mask==5 else 0)),.006) as p:
            p.block((0,0,.048),(.918,.262,.074),INK)
            for s in (-1,1):
                p.block((s*.32,0,.096),(.139,.588,.162),TEAL)
                for t in (-1,1):
                    p.drum(s*.32,t*.221,.167,.206,.044,BRIGHT,seg=6)
        def move(f):
            roll.rotation_euler.x=pi*f
    else:
        # At branches the mesh turns out of the plane of the shaft. The
        # narrow dark seat makes a missing connection visible from a distance.
        sides = [i for i in range(4) if mask & (1 << i)]
        with Part(body,.007) as p:
            p.drum(0,0,.0,.194,.328,TEAL,seg=8)
            p.drum(0,0,.195,.325,.294,INK,seg=8)
            p.drum(0,0,.321,.412,.087,BRIGHT)
        journal = rigid(motion,(0,0,.416))
        cog(journal,(0,0,0),.268,12,SAFFRON if len(sides)>1 else GOLD,4)
        def move(f):
            journal.rotation_euler.z=tau*f/4
    for side in sides:
        link=assembly(body,turn=(0,0,-side*pi/2))
        with Part(link,.003) as p:
            add_boundary_flange_port(p.bm,0,.5,mat_iron=IRON,mat_brass=GOLD,mat_steel=BRIGHT)
            p.rod((0,.31,.24),(0,.385,.24),.169,STEEL)
            p.rod((0,.28,.24),(0,.332,.24),.17,TEAL)
            p.rod((0,.385,.24),(0,.416,.24),.158,CU)
            if not straight:
                p.rod((0,.084,.24),(0,.329,.24),.109,BRIGHT)
    return move


def platform(body,motion):
    # Native inserter arm remains articulated by Factorio. The floor bearing
    # actually shows the through-shaft along the axis perpendicular to the arm.
    with Part(body,.009) as p:
        p.drum(0,0,.027,.187,.406,IRON,seg=8)
        p.drum(0,0,.187,.222,.354,TEAL,seg=12)
        p.drum(0,0,.221,.292,.271,STEEL,seg=10)
        p.rim((0,0,.292),.276,.059,.049,SAFFRON)
        p.drum(0,0,.29,.363,.168,INK)
        p.bolts(0,0,.226,.303,8,.029)
    return lambda f: None
