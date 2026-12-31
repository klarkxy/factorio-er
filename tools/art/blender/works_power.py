"""Rotating machines. All high-contrast parts are geometry, including the pump rods."""
from math import pi, tau, sin, cos, sqrt, atan2
from works_kit import (
    IRON, INK, STEEL, BRIGHT, GOLD, CU, TEAL, SAFFRON, BONE, RED, OAK, BLUE, GLASS,
    SIDES, ROTX, ROTY, Part, assembly, rigid, tube, foot, angles, gauge, flywheel, cog,
)


def wheel(body,motion):
    foot(body,3,narrow=True)
    # Open spillway. Ground-facing contact is handled at the selected water edge.
    with Part(body,.02) as p:
        p.block((0,0,.048),(1.843,2.811,.08),GLASS)
        for s in SIDES:
            p.block((s*.992,0,.206),(.16,2.642,.214),OAK)
            p.block((s*.989,0,.735),(.253,.547,1.112),TEAL)
            p.block((s*.989,0,1.346),(.342,.63,.144),IRON)
            for t in SIDES:
                p.beam((s*1.017,t*.866,.222),(s*1.017,t*.149,1.159),.137,.154,STEEL)
                p.drum(s*.978,t*.187,1.43,1.507,.065,GOLD,seg=6)
            p.rod((s*.832,0,1.12),(s*1.224,0,1.12),.218,BRIGHT)
            p.rod((s*1.125,0,1.12),(s*1.192,0,1.12),.299,CU)
    mill = rigid(motion,(0,0,1.126))
    with Part(mill,.011) as p:
        p.rod((-1.23,0,0),(1.23,0,0),.14,STEEL)
        for s in SIDES:
            p.rim((s*.728,0,0),1.029,.118,.113,IRON,turn=ROTY)
            p.rim((s*.745,0,0),.89,.047,.092,GOLD,turn=ROTY)
            for a in angles(8):
                p.block((s*.727,.52*cos(a),.52*sin(a)),(.119,.95,.093),OAK,(a,0,0))
        for i,a in enumerate(angles(12)):
            paddle=assembly(mill,turn=(a,0,0))
            with Part(paddle,.012) as blade:
                blade.block((0,1.019,0),(1.519,.225,.143),OAK)
                blade.block((0,1.146,.019),(1.556,.063,.163),SAFFRON if i%3==0 else STEEL)
                for s in SIDES:
                    blade.block((s*.531,1.02,.038),(.058,.255,.15),IRON)
                    blade.rod((s*.531,1.18,0),(s*.531,1.206,0),.041,BRIGHT,seg=6)
    pinion=rigid(motion,(1.234,0,1.121))
    cog(pinion,(0,0,0),.429,12,SAFFRON,4)
    def move(f):
        mill.rotation_euler.x = -pi*f/2
        pinion.rotation_euler = (-pi*f/2,pi/2,0)
    return move


def inertia(body,motion):
    foot(body,3)
    with Part(body,.018) as p:
        p.drum(0,-.14,.249,.48,1.118,TEAL)
        p.rim((0,-.14,.517),1.132,.113,.134,STEEL)
        p.bolts(0,-.14,.591,1.074,24,.029)
        for s in SIDES:
            p.block((s*1.016,.641,.699),(.426,.478,.867),IRON)
            p.block((s*1.018,.64,1.149),(.415,.483,.118),TEAL)
            p.drum(s*1.016,.641,1.21,1.308,.117,CU,seg=8)
            p.block((s*1.102,-.413,.64),(.246,.647,.298),SAFFRON)
    for s in SIDES:
        tube(body, [(s*1.022,.65,1.19),(s*.654,.863,.956),(s*.379,.962,.518),
                    (s*.104,.962,.336)],.051)
    rotor = rigid(motion,(0,-.164,.783))
    flywheel(rotor,1.08,8,SAFFRON)
    with Part(rotor,.012) as p:
        p.rim((0,0,-.11),1.077,.267,.21,IRON)
        p.rim((0,0,.167),1.053,.048,.08,BRIGHT)
        p.rim((0,0,.114),.383,.057,.063,CU)
        p.bolts(0,0,.114,.26,8,.032)
    gauge(body,0,.911,.618,.182)
    def move(f):
        rotor.rotation_euler.z = tau*f/4
    return move


def prime(body,motion):
    foot(body,3)
    # Horizontal steam cylinder, slide guides, crosshead and a crank on a vertical spindle.
    with Part(body,.022) as p:
        p.block((-.102,-.594,.464),(2.178,.668,.409),TEAL)
        p.drum(.54,-.461,.33,.826,.663,IRON)
        p.block((-.788,-.534,.881),(.751,.769,.66),IRON)
        for y in (-.748,-.274):
            p.rod((-.913,y,1.04),(.376,y,1.04),.091,BRIGHT)
        p.rod((-1.187,-.511,1.124),(-.587,-.511,1.124),.303,CU)
        for x in (-1.166,-.855,-.639):
            p.rod((x-.034,-.511,1.124),(x+.034,-.511,1.124),.35,STEEL)
        p.block((-.21,.667,.661),(1.842,.601,.744),TEAL)
        for s in SIDES:
            p.rod((s*.694,.647,.831),(s*.694,.647,1.54),.259,IRON)
            p.drum(s*.694,.647,1.489,1.61,.31,STEEL)
            p.drum(s*.694,.647,1.62,1.769,.17,CU)
            p.drum(s*.694,.647,1.761,1.849,.083,BRIGHT,seg=6)
        p.block((0,.652,1.36),(.582,.613,.245),INK)
    with Part(body,.007) as p:
        for x in (-.69,.69):
            p.bolts(x,.647,1.621,.25,6,.031)
            for z in (.925,1.041,1.16,1.283,1.412):
                p.rim((x,.647,z),.293,.053,.049,TEAL)
        p.vents(-.184,-.968,.747,.617,3)
    gauge(body,0,.703,1.51,.215)
    for s in SIDES:
        tube(body,[(s*.694,.439,1.436),(s*1.136,.473,1.392),(s*1.19,.175,.758),
                   (s*1.086,-.202,.365)],.071,CU)
    rotor = rigid(motion,(.54,-.508,.998))
    flywheel(rotor,.658,6,SAFFRON)
    with Part(rotor,.009) as p:
        p.drum(.374,0,.06,.335,.091,BRIGHT)
        p.drum(.374,0,.33,.382,.082,GOLD,seg=6)
    drive = rigid(motion,(0,-.508,1.254))
    with Part(drive,.01) as p:
        p.block((.39,0,0),(.779,.106,.103),BRIGHT)
        for x in (0,.78):
            p.drum(x,0,-.041,.061,.116,IRON)
            p.drum(x,0,.049,.098,.058,GOLD,seg=6)
    slider = assembly(motion)
    with Part(slider,.014) as p:
        p.block((0,-.508,1.13),(.175,.33,.173),STEEL)
        p.rod((-.804,-.508,1.138),(0,-.508,1.138),.072,BRIGHT)
    def move(f):
        a = tau*f
        rotor.rotation_euler.z = a
        dx,dy = .374*cos(a),.374*sin(a)
        span = sqrt(.78**2 - dy**2)
        drive.parent.location.x = slider.location.x = .54 + dx - span
        drive.rotation_euler.z = atan2(dy,span)
    return move


def vane(root,r,n,paint):
    with Part(root,.008) as p:
        for i,a in enumerate(angles(n)):
            p.block((r*.553*cos(a),r*.553*sin(a),0),(r*.857,r*.32,.054),
                    paint if i%2==0 else STEEL,(.247,0,a+.388))
        p.drum(0,0,-.058,.088,r*.282,IRON)
        p.drum(0,0,.091,.142,r*.143,GOLD,seg=6)
