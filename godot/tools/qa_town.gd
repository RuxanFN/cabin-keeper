extends Node
## Dev helper: `godot_console --path godot -- --inn --qa-town <dir>` streams Maplewood Falls in at once (no drive), then
## saves views of it (entrance, the square, the bridges, the falls, the lake...) at 5 PM and 9 PM as town_<view>_<hour>.png.
## With `--qa-traffic` it saves the town's cars along their ways (traffic_<view>.png), and with `--qa-air` only the chimney smoke, the pigeons and crows and a gust (air_<view>.png).
## With `--qa-snow` it saves only close-ups of the world's snow denting like the yard's (SnowTrails): a boot trail, a bear's
## paws and a tyre groove pressed into the town's ground and into the road's hillside, as snow_<where>.png.
## `-- --inn --qa-town-life <dir>` (town life): each clerk at their counter at 5 PM and a close-up of their feet
## (clerk_, clerkfeet_, clerktop_<kind>.png; QA_TOWN_ONLY=bakery,gas for some), each shop's door sign at 5 PM and the bakery's after midnight (sign_<kind>_open/closed).
## With `--qa-signs` it saves each shop's painted sign from the street and close up, at the QA_HOURS (sign_<shop>_<far|near>_<hour>.png).
## Later town-life PRs add their views here.

var dir := ""
const VIEWS := {   # name -> [eye, look-at], in the town's own space (town_map.py)
	"entrance": [Vector3(-27, 2.0, 1.6), Vector3(10, 1.5, -6)],
	"arc_wood": [Vector3(-22.0, 1.7, 1.5), Vector3(-36.0, 1.5, -12.0)],     # the firs where it stood until 2027
	"cafe": [Vector3(-11, 1.7, -1.5), Vector3(-5, 2.6, -10)],
	"maple": [Vector3(5.5, 1.8, -12), Vector3(2, 2.2, -30)],
	"bridge": [Vector3(22, 2.2, 5), Vector3(40, 1.0, -4)],
	"square": [Vector3(50, 9, -1), Vector3(66, 0, -20)],
	"pondmouth": [Vector3(40.0, 1.9, 20.5), Vector3(47, -0.6, 26.0)],   # the river's last bank, by the pond (it was yellow, 2026-12-23)
	"pond": [Vector3(48, 4.5, 40), Vector3(56, -0.5, 28)],
	"gazebo": [Vector3(60, 1.7, -10), Vector3(66, 2.5, -24)],
	"townhall": [Vector3(68, 1.8, -14), Vector3(70, 5, -38)],
	"hall_wide": [Vector3(66, 2.2, -8), Vector3(67, 7, -42)],          # the town hall across the square
	"hall_portico": [Vector3(62.5, 1.7, -31.5), Vector3(67, 4.5, -38)],   # its steps, columns and door
	"hall_cupola": [Vector3(57, 15, -28), Vector3(67, 15, -43.7)],       # the cupola and roof
	"hall_side": [Vector3(78, 1.8, -34.5), Vector3(72, 4, -44)],         # its east side and the flagpole
	"bandstand": [Vector3(59, 1.7, -13.5), Vector3(64, 2.6, -17.5)],     # the bandstand up close
	"square_lamp": [Vector3(57.5, 1.7, -19), Vector3(55.6, 3, -22.9)],    # a corner lamp post and a bench
	"lobby_door": [Vector3(67, 2.6, -38.9), Vector3(67, 2.2, -46)],          # the town hall lobby from just inside the door
	"lobby_counter": [Vector3(64.2, 2.6, -41), Vector3(67.5, 2.1, -47)],    # the clerk's counter, seal and flags
	"lobby_left": [Vector3(71.5, 2.6, -40), Vector3(61, 2.3, -44)],         # the left wall: portraits, notice board, the charter
	"lobby_right": [Vector3(62.5, 2.6, -40.5), Vector3(73, 2.3, -44.5)],    # the right wall: the clock, the lectern
	"lobby_back": [Vector3(67, 2.6, -46.5), Vector3(67, 2.0, -38.5)],       # back toward the door and the benches
	"covered": [Vector3(27, 2.0, -33), Vector3(38, 2.0, -42)],
	"falls": [Vector3(57, 2.6, -64), Vector3(50, 3.0, -81)],
	"falls_street": [Vector3(51, 1.9, -47), Vector3(50, 13.0, -81)],   # the town's falls with the great ones behind them
	"mill": [Vector3(48, 2.2, -55), Vector3(38, 2.0, -66)],
	"lake": [Vector3(63, 3.0, 9), Vector3(58, 0.0, 30)],
	"chapel": [Vector3(94, 2.0, -27), Vector3(101, 6.0, -50)],
	"aerial": [Vector3(45, 70, 45), Vector3(45, 0, -25)],
	"east_air": [Vector3(95, 150, 150), Vector3(95, 0, 15)],   # the east side (town_map.py LOTS_EAST), 2026-12-24
	"east_main": [Vector3(101, 1.7, -22.5), Vector3(125, 2.2, -10)],
	"east_lights": [Vector3(125, 1.7, -11.5), Vector3(139, 2.6, -11)],
	"east_lights_air": [Vector3(138, 20, 8), Vector3(138, 0, -12)],
	"clothing": [Vector3(125.0, 1.7, -16.0), Vector3(125.4, 2.4, -6)],
	"clothing_win": [Vector3(127.6, 1.7, -9.0), Vector3(128.0, 1.8, -5.4)],
	"glass_along": [Vector3(123.0, 1.7, -7.6), Vector3(130.0, 1.8, -5.0)],   # along the shop window: the street and sky in it (shop_glass.gdshader)
	"clothing_side": [Vector3(133.5, 2.2, -11.5), Vector3(125, 2.0, -3)],
	"shore_stop": [Vector3(128, 1.7, 21), Vector3(140, 1.6, 18)],
	"cedar": [Vector3(138, 1.7, 8), Vector3(139, 2.0, 36)],
	"mill_road": [Vector3(172, 1.7, -8), Vector3(170, 2.0, 30)],
	"crescent": [Vector3(131, 1.7, -40), Vector3(150, 2.0, -62)],
	"dead_end": [Vector3(178, 1.7, -19), Vector3(191, 1.8, -42)],
	"station_street": [Vector3(186, 1.8, -41), Vector3(198, 3.0, -66)],   # the railway station past the mill road's dead end (station.gd)
	"station_front": [Vector3(207.4, 3.2, -58), Vector3(198, 2.6, -75)],
	"station_platform": [Vector3(200.4, 2.5, -56), Vector3(200.8, 2.4, -80)],
	"station_tunnel": [Vector3(200.6, 2.6, -76), Vector3(203.8, 3.0, -92)],
	"station_back": [Vector3(186, 3.0, -62), Vector3(195, 2.6, -74)],
	"station_steps": [Vector3(194.5, 2.0, -47.5), Vector3(200.5, 1.0, -56)],
	"station_air": [Vector3(176, 26, -44), Vector3(200, 0, -74)],
	"station_hill": [Vector3(206.5, 2.2, -78), Vector3(204, 4.0, -100)],
	"heron": [Vector3(88, 1.7, 76), Vector3(76, 1.6, 52)],
	"pine_loop": [Vector3(63, 1.7, 86), Vector3(35, 2.0, 72)],
	"quarry": [Vector3(116, 1.7, 80), Vector3(135, 2.0, 100)],
	"ridge_east": [Vector3(126, 9, -52), Vector3(108, 5, -88)],
	"south_edge": [Vector3(60, 1.7, 103), Vector3(75, 1.5, 125)],
	"east_edge": [Vector3(176, 12, 60), Vector3(212, 1, 78)],
	"squaretop": [Vector3(64, 30, 6), Vector3(64, 0, -17)],
	"mainjoin": [Vector3(38, 4.0, 4), Vector3(54, 0.5, -10)],
	"lakeloop": [Vector3(71, 7, 1), Vector3(62, 0, 15)],
	"diner": [Vector3(3.5, 1.7, -3.6), Vector3(8.5, 3.0, 8.5)],
	"dinerpark": [Vector3(4, 9, -2), Vector3(7, 0, 5)],
	"dinerin": [Vector3(9.5, 2.3, 9.6), Vector3(4.5, 0.7, 13.5)],
	"cafein": [Vector3(-4.4, 2.1, -11.4), Vector3(-7.6, 1.1, -16.4)],
	"cafepark": [Vector3(-4.0, 9.0, -3.4), Vector3(-7.0, 0.1, -7.9)],
	"kerb": [Vector3(-1.0, 1.3, -3.2), Vector3(-9.0, 0.0, -6.8)],
	"sign": [Vector3(-22.6, 1.55, 6.4), Vector3(-18.4, 1.7, 9.2)],
	"signclose": [Vector3(-21.0, 1.9, 7.4), Vector3(-18.4, 1.9, 9.2)],
	"dinersign": [Vector3(5.0, 2.4, -2.0), Vector3(8.5, 4.4, 8.5)],
	"dinerleaf": [Vector3(5.5, 4.6, 1.2), Vector3(8.3, 4.6, 8.5)],
	"sidewalk": [Vector3(57.5, 1.5, 0.8), Vector3(61, 0, -3.5)],
	"st_north": [Vector3(-6, 1.7, 2.6), Vector3(-6, 0.4, -6)],
	"st_south": [Vector3(8, 1.7, -2.4), Vector3(8, 0.4, 6)],
	"st_air": [Vector3(0, 22, 14), Vector3(0, 0, -2)],
	"main_park": [Vector3(26, 1.7, 3), Vector3(23, 0.3, -6)],
	"main_air": [Vector3(30, 22, 12), Vector3(30, 0, -6)],
	"walk_low": [Vector3(-10, 0.9, -4.6), Vector3(-2, 0.0, -4.6)],
	"j_main": [Vector3(20, 14, 3), Vector3(20, 0, -0.5)],
	"j_maple": [Vector3(4, 14, -3), Vector3(4, 0, -6.5)],
	"j_sw": [Vector3(52, 14, -6), Vector3(52, 0, -9.5)],
	"j_nw": [Vector3(52, 14, -22), Vector3(52, 0, -25.5)],
	"j_church": [Vector3(78, 14, -14), Vector3(78, 0, -17.5)],
	"j_lake": [Vector3(64, 14, -4), Vector3(64, 0, -7.5)],
	"j_loop": [Vector3(63, 14, 5), Vector3(63, 0, 1.5)],
	"b_main": [Vector3(33, 16, 4), Vector3(33, 0, -0.5)],
	"b_maple": [Vector3(35, 16, -36), Vector3(35, 0, -40.5)],
	"signals": [Vector3(42, 3.0, -1.0), Vector3(53, 2.5, -9.5)],
	"signals_air": [Vector3(44, 16, 2), Vector3(53, 0, -11)],
	"stall_air": [Vector3(-6, 14, 18), Vector3(-6, 0, 4)],
	"stalls": [Vector3(-14, 1.6, 1.6), Vector3(-6, 0.2, 7.5)],
	"maple_stop": [Vector3(6.5, 1.7, -16), Vector3(4.0, 1.2, -6)],
	"square_yield": [Vector3(48, 1.7, -32), Vector3(52, 1.2, -26)],
	"speed_sign": [Vector3(-24, 1.6, 1.6), Vector3(-17.5, 1.8, 6.8)],
	"houses_maple": [Vector3(-1, 12, -16), Vector3(-4, 0, -30)],
	"gro_street": [Vector3(-2, 1.7, 1.5), Vector3(-9, 1.6, 12)],
	"h05": [Vector3(6, 16, -12), Vector3(13, 0, -18)],
	"curb_n": [Vector3(-8, 1.5, -1.2), Vector3(-5, 0.0, -3.4)],
	"curb_s": [Vector3(-8, 1.5, 1.2), Vector3(-5, 0.0, 3.4)],
	"bank_low": [Vector3(-12, 0.5, -2.2), Vector3(-6, 0.1, -3.2)],
	"cafe_front": [Vector3(-4.0, 1.7, -4.0), Vector3(-7.0, 2.4, -10.4)],
	"cafe_air": [Vector3(-7.0, 9.0, -2.0), Vector3(-7.0, 1.5, -10.0)],
	"bakery_front": [Vector3(-12.0, 1.7, -3.6), Vector3(-15.0, 2.6, -10.4)],
	"bakery_air": [Vector3(-15.0, 9.0, -2.0), Vector3(-15.0, 1.5, -10.0)],
	"nwcorner": [Vector3(50.0, 2.4, -22), Vector3(49, 0, -33)],
	"eastjoin": [Vector3(83, 2.2, -11), Vector3(77, 0, -18.5)],
	"fallsjoin": [Vector3(42, 2.4, -33), Vector3(49, 0, -42)],
	"walk_a": [Vector3(47, 2.2, -2), Vector3(44, 0, -9)],    # sidewalk spots the audit flagged (gaps, stretch)
	"walk_b": [Vector3(55, 2.2, -1), Vector3(52, 0, -6)],
	"walk_c": [Vector3(46, 2.4, -20), Vector3(49, 0, -26)],
	"walk_d": [Vector3(92, 2.4, -19), Vector3(88, 0, -25)],
	"lamps": [Vector3(30, 1.8, 7), Vector3(38, 4.5, -2)],     # Main Street's lamps
	"lamp_close": [Vector3(31, 5.0, 8), Vector3(26.2, 6.2, 3.0)],
	"bridge_in": [Vector3(31.5, 1.7, -40.6), Vector3(41, 2.6, -41)],   # inside the covered bridge: the string lights
	"shore": [Vector3(66, 2.6, -3), Vector3(84, 1.0, 12)],    # Shore Lane off Lake Lane, to the ice cream parlour
	"shore_air": [Vector3(74, 40, -8), Vector3(80, 0, 12)],
	"gas_walk": [Vector3(-14, 1.7, 3.5), Vector3(-28, 0.2, 8.0)],     # the walk across the gas station's front, its driveway ramp
	"gas_walk_air": [Vector3(-27, 13, 17), Vector3(-29, 0, 7)],
	"island": [Vector3(62, 2.0, 5.2), Vector3(62, 3.0, 13)],          # the cul-de-sac's planter and its giant maple
	"pines_close": [Vector3(26.5, 1.7, 29.5), Vector3(31, 2.2, 38)],   # the stylised card pines up close
	"pines_maple": [Vector3(92, 1.8, 14.5), Vector3(99, 2.6, 23.5)],   # a card pine beside a town maple
	"island_close": [Vector3(60.2, 1.5, 9.6), Vector3(62, 0.4, 13)],
	"po_front": [Vector3(12, 1.7, -3.2), Vector3(15.5, 0.2, -8.5)],    # the post office's forecourt (no floating snow)
	"bridge_walk": [Vector3(25.5, 1.6, 3.0), Vector3(33, 0.6, 0.6)],
	"town_maples": [Vector3(30, 30, 30), Vector3(45, 0, -5)],
	"yard_01": [Vector3(2, 1.7, -27), Vector3(-3.5, 0.8, -32)],   # the fenced yards (town_map.py HOUSE_YARDS)
	"yard_02": [Vector3(9.5, 1.7, -36.5), Vector3(4.5, 0.8, -40)],
	"yard_03": [Vector3(18, 1.7, -39.5), Vector3(14, 0.8, -46)],
	"yard_04": [Vector3(29, 1.7, -43.5), Vector3(26, 0.8, -50)],
	"yard_04_back": [Vector3(22, 3.2, -62.5), Vector3(26, 0.6, -55.5)],
	"yard_06": [Vector3(15.5, 1.7, -34.5), Vector3(20, 0.8, -28)],
	"yard_08": [Vector3(58.5, 1.7, -59), Vector3(66, 0.8, -58)],
	"yard_09": [Vector3(61.5, 1.7, -70.5), Vector3(67, 0.8, -67.5)],
	"yard_12": [Vector3(74, 1.7, 8.5), Vector3(76.5, 0.8, 16)],
	"yard_14": [Vector3(25.5, 1.8, 3.0), Vector3(25.3, 0.6, 9)],
	"yard_15": [Vector3(47.5, 1.7, 0.5), Vector3(45, 0.8, 7)],
	"yard_15_back": [Vector3(49.5, 2.8, 16), Vector3(44, 0.6, 11.5)],
	"yards_air": [Vector3(14, 24, -24), Vector3(12, 0, -47)],
	"patch": [Vector3(8.6, 2.2, -68), Vector3(7, 0.5, -74)],
	"yard_14_back": [Vector3(19.5, 3.4, 21), Vector3(23.5, 0.5, 15)],
	"yard_02_side": [Vector3(-6.5, 3.6, -41.5), Vector3(-0.5, 0.6, -38.6)],
	"fir_lot": [Vector3(95, 3.4, -46.5), Vector3(88, 0.5, -57)],
}
const ONLY_ENV := "QA_TOWN_ONLY"   ## comma list of views to save (all when unset)
const ROAD_VIEWS := {   # name -> [eye (x, z), look-at (x, z)] in the road's own space (build_road.py), eyes 1.7 m over the ground
	"way_1": [Vector2(108.5, 436), Vector2(104, 470)],     # the way into Maplewood Falls, from the last bend to the town sign (town_way.gd)
	"way_2": [Vector2(105, 460), Vector2(99, 495)],
	"way_3": [Vector2(99.5, 484), Vector2(98.5, 520)],
	"way_4": [Vector2(98.5, 506), Vector2(98.5, 545)],
	"way_5": [Vector2(98.5, 526), Vector2(98.5, 566)],
	"way_back": [Vector2(97, 540), Vector2(98.5, 500)],
	"way_gate": [Vector2(106.7, 404.9), Vector2(110.2, 422.3)],
	"way_gate_near": [Vector2(110.7, 413.2), Vector2(108.1, 420.4)],
	"way_barn": [Vector2(110.6, 445.6), Vector2(121.8, 442.3)],
	"way_farm": [Vector2(108.5, 448.3), Vector2(93.4, 452.5)],
	"way_gold": [Vector2(105.4, 453.8), Vector2(117.3, 464.9)],
	"way_teal": [Vector2(105.2, 468.2), Vector2(88.9, 471.4)],
	"way_slate": [Vector2(101.8, 483.6), Vector2(86.1, 489.0)],
	"way_rose": [Vector2(97.6, 496.2), Vector2(112.1, 504.8)],
	"way_sage": [Vector2(100.1, 504.3), Vector2(84.9, 510.9)],
	"way_fire": [Vector2(107.5, 477.5), Vector2(113.9, 483.6)],
	"way_fire_near": [Vector2(110.2, 480.0), Vector2(113.0, 483.4)],
	"way_fort": [Vector2(110.1, 477.4), Vector2(115.5, 486.6)],
	"way_car": [Vector2(92.0, 466.5), Vector2(86.5, 477.7)],
	"way_hill": [Vector2(98.2, 492.2), Vector2(82.0, 499.0)],
	"way_north_aerial": [Vector2(100, 425), Vector2(100, 475)],
	"way_mid_aerial": [Vector2(125, 480), Vector2(97, 512)],
	"way_west_aerial": [Vector2(65, 490), Vector2(98, 520)],
	"spur_a_mouth": [Vector2(14, 126), Vector2(27, 158)],
	"spur_a_stem": [Vector2(24, 158.5), Vector2(-19, 154)],
	"spur_a_t": [Vector2(-6, 158), Vector2(-21, 154)],
	"spur_trailhead": [Vector2(-46, 120), Vector2(-72, 128)],
	"spur_cabins": [Vector2(-31, 190), Vector2(-41, 212)],
	"spur_b_mouth": [Vector2(46, 364), Vector2(68, 372)],
	"spur_c_mouth": [Vector2(-5, 330), Vector2(18, 352)],
	"site_ski_aerial": [Vector2(-50, 95), Vector2(-110, 150)],
	"site_ski": [Vector2(-70, 127), Vector2(-112, 152)],
	"site_ski_in": [Vector2(-84, 135.5), Vector2(-118, 152)],
	"site_ski_porch": [Vector2(-121.5, 143), Vector2(-124, 139)],
	"site_ski_fell": [Vector2(-122, 170), Vector2(-126, 164)],
	"site_ski_fire": [Vector2(-96, 146), Vector2(-122, 139)],
	"site_ski_station": [Vector2(-108, 151), Vector2(-120, 164)],
	"site_ski_yard": [Vector2(-116, 143), Vector2(-96, 160)],
	"site_ski_up": [Vector2(-112, 176), Vector2(-150, 215)],
	"site_ski_top": [Vector2(-215, 300), Vector2(-198, 290)],
	"site_ski_deck": [Vector2(-204, 301), Vector2(-190, 296)],
	"site_ski_gate": [Vector2(-200, 290), Vector2(-188, 280)],
	"site_ski_down": [Vector2(-191, 283), Vector2(-160, 225)],
	"site_mine_aerial": [Vector2(-120, 470), Vector2(-218, 507)],   # the lots of data/map_sites.json
	"site_mine": [Vector2(-168, 505), Vector2(-240, 510)],
	"site_mine_road": [Vector2(-60, 492), Vector2(-120, 499)],
	"site_syrup": [Vector2(46, 471), Vector2(27, 497)],
	"site_syrup_aerial": [Vector2(70, 450), Vector2(27, 497)],
	"site_carnival": [Vector2(142, 372), Vector2(187, 378)],
	"site_carnival_aerial": [Vector2(125, 335), Vector2(187, 385)],
	"site_balloons": [Vector2(148, 450), Vector2(180, 465)],
	"site_balloons_aerial": [Vector2(150, 425), Vector2(180, 465)],
	"spur_aerial": [Vector2(25, 120), Vector2(-15, 160)],
	"lane_mouth": [Vector2(33, 180), Vector2(38, 215)],
	"lane_back": [Vector2(38, 208), Vector2(31, 176)],
	"spur_a_tclose": [Vector2(-9, 157.6), Vector2(-21, 156)],
	"cut_along": [Vector2(6, 88), Vector2(14, 125)],
	"cut_close": [Vector2(7.5, 106), Vector2(1, 110)],
	"cut_behind": [Vector2(-5, 104), Vector2(5, 110)],
	"cut_behind2": [Vector2(-2, 122), Vector2(8, 112)],
	"cut_behind3": [Vector2(-8, 92), Vector2(4, 100)],
	"cut_end": [Vector2(20, 124), Vector2(27, 152)],
	"village_river": [Vector2(108.7, 157.2), Vector2(137.5, 142.8)],   # the fishing village's river from its bank, the lamps and windows in it
	"maple_ave": [Vector2(98, 462), Vector2(98, 540)],     # the maples lining the way into Maplewood Falls
	"maple_close": [Vector2(103, 500), Vector2(99, 512)],
	"cut_stop": [Vector2(30, 138), Vector2(20, 154)],
	"drive_join": [Vector2(3, 44), Vector2(3, 64)],
	"drive_back": [Vector2(4, 72), Vector2(3, 50)],
	"spur_a_near": [Vector2(34, 156), Vector2(22, 151)],
	"spur_a_far": [Vector2(34, 158), Vector2(22, 163)],
	"spur_a_join": [Vector2(22, 150), Vector2(26, 160)],
	"spur_b_aerial": [Vector2(50, 345), Vector2(66, 385)],
	"spur_c_aerial": [Vector2(5, 320), Vector2(30, 345)],
	"porch_w": [Vector2(-3.0, 7.8), Vector2(-3.7, 4.3)],     # the snow by the porch's west end (snow.gdshader's ring cut-out)
	"porch_w2": [Vector2(-1.0, 7.2), Vector2(-4.0, 4.6)],
	"bay_aerial": [Vector2(6.5, 4), Vector2(7.5, 18)],      # the old bay: no pad, no lines, no signpost
	"creek": [Vector2(-2, 282), Vector2(30, 294)],          # the frozen creek under the bridge, filled
	"creek_aerial": [Vector2(-14, 270), Vector2(10, 293)],
}
const SHOP_VIEWS := {   # name -> [shop node, eye, look-at], in the shop's own space (front wall at z 0, inside toward -z)
	"inn_front": ["Inn", Vector3(-4.0, 2.4, 11.5), Vector3(0.0, 4.0, -4.5)],
	"welcome_speed": ["Welcome", Vector3(-6.0, 1.7, 9.0), Vector3(0.5, 1.8, 0.0)],   # the town sign and the speed sign beside it
	"welcome_back": ["Welcome", Vector3(5.0, 1.7, 8.0), Vector3(-1.0, 1.8, 0.0)],
	"inn_porch": ["Inn", Vector3(-3.5, 1.7, 5.5), Vector3(1.0, 1.4, 0.5)],
	"inn_west": ["Inn", Vector3(-17.0, 3.0, -1.0), Vector3(0.0, 4.5, -4.5)],
	"inn_back": ["Inn", Vector3(6.0, 3.0, -21.0), Vector3(0.0, 3.5, -4.5)],
	"cafe_in": ["Cafe", Vector3(2.8, 1.65, -0.9), Vector3(-1.2, 1.3, -5.2)],
	"cafe_counter": ["Cafe", Vector3(-0.6, 1.75, -3.2), Vector3(0.9, 1.6, -5.4)],
	"cafe_tables": ["Cafe", Vector3(2.9, 1.9, -5.5), Vector3(-2.2, 0.9, -1.8)],
	"cafe_window": ["Cafe", Vector3(1.2, 1.6, -3.0), Vector3(1.4, 1.5, 0.5)],
	"cafe_door": ["Cafe", Vector3(-1.05, 1.7, 2.8), Vector3(-1.05, 1.2, -0.5)],
	"bakery_in": ["Bakery", Vector3(2.9, 1.65, -0.7), Vector3(-0.8, 1.2, -4.8)],
	"bakery_behind": ["Bakery", Vector3(-2.6, 1.7, -4.1), Vector3(1.0, 1.2, -6.4)],
	"bakery_case": ["Bakery", Vector3(-1.6, 1.55, -2.3), Vector3(-1.6, 1.1, -3.4)],
	"bakery_door": ["Bakery", Vector3(-0.05, 1.7, 2.8), Vector3(-0.05, 1.2, -0.5)],
	"gro_in": ["Grocery", Vector3(0.0, 1.65, -0.6), Vector3(0.3, 1.1, -5.0)],
	"gas_in": ["Gas", Vector3(2.4, 1.65, -0.5), Vector3(-2.0, 1.1, -4.4)],      # the walk-in shop at Hollis Oil & Gas
	"gas_in2": ["Gas", Vector3(-0.2, 1.65, -0.8), Vector3(1.0, 1.2, -5.1)],
	"gas_in3": ["Gas", Vector3(2.0, 1.65, -4.1), Vector3(-3.0, 1.2, -1.8)],
	"gas_in4": ["Gas", Vector3(-3.4, 1.65, -3.9), Vector3(1.5, 1.2, -1.2)],
	"garage_front": ["Gas", Vector3(-7.7, 1.8, 6.5), Vector3(-7.7, 1.4, -3.0)],   # the mechanic's bay, its door held up for these (garage.gd)
	"garage_in": ["Gas", Vector3(-9.2, 1.9, -0.7), Vector3(-5.4, 1.1, -5.4)],
	"garage_bench": ["Gas", Vector3(-6.6, 1.7, -3.2), Vector3(-4.4, 1.2, -5.2)],
	"garage_back": ["Gas", Vector3(-6.0, 1.8, -1.2), Vector3(-8.6, 1.2, -6.6)],
	"garage_out": ["Gas", Vector3(-5.2, 1.9, -6.0), Vector3(-8.6, 1.5, 0.0)],
	"gas_door": ["Gas", Vector3(0.4, 1.65, 3.6), Vector3(0.0, 1.3, -2.0)],
	"gas_wall": ["Gas", Vector3(-0.5, 1.65, -2.2), Vector3(3.9, 1.9, -4.4)],   # the side walls' cream finish, the wainscot
	"gas_wall2": ["Gas", Vector3(0.5, 1.65, -2.2), Vector3(-3.9, 1.9, -4.4)],
	"arc_front": ["Arcade", Vector3(1.5, 1.7, 8.5), Vector3(0, 2.8, 0)],          # the arcade from its court (town_map.py arcade.py)
	"arc_street": ["Arcade", Vector3(-14.0, 1.7, 12.0), Vector3(0.0, 2.6, 0)],     # from the road, coming into town
	"arc_air": ["Arcade", Vector3(15, 13, 17), Vector3(0, 1.5, -3)],
	"arc_marquee": ["Arcade", Vector3(-3.0, 2.2, 6.0), Vector3(0, 4.2, 1.5)],
	"arc_side": ["Arcade", Vector3(12, 2.0, 4.0), Vector3(7.5, 2.4, -5)],
	"arc_in": ["Arcade", Vector3(0.3, 1.65, -0.8), Vector3(0, 1.3, -8)],
	"arc_left": ["Arcade", Vector3(-1.2, 1.65, -1.4), Vector3(-6.8, 1.4, -6.0)],
	"arc_right": ["Arcade", Vector3(1.2, 1.65, -1.4), Vector3(6.8, 1.4, -6.5)],
	"arc_cab": ["Arcade", Vector3(-1.3, 1.7, -4.0), Vector3(-2.7, 1.55, -4.0)],    # Cocoa Catch's cabinet up close
	"arc_claw": ["Arcade", Vector3(5.4, 1.75, -3.2), Vector3(7.3, 1.35, -3.2)],
	"arc_counter": ["Arcade", Vector3(0.4, 1.7, -7.4), Vector3(0, 1.6, -11.6)],
	"arc_table": ["Arcade", Vector3(2.2, 1.6, -3.6), Vector3(4.6, 0.8, -1.2)],
	"arc_back": ["Arcade", Vector3(0, 1.7, -10.0), Vector3(0, 1.4, 0)],
	"ch_front": ["Church", Vector3(3.0, 2.0, 17.0), Vector3(0, 6.0, -6.0)],      # the church (church.py), from the chapel round
	"ch_air": ["Church", Vector3(16.0, 17.0, 12.0), Vector3(0, 4.0, -11.0)],
	"ch_tower": ["Church", Vector3(3.5, 9.0, 7.0), Vector3(0, 13.5, -1.7)],     # the belfry and the bell
	"ch_side": ["Church", Vector3(13.0, 2.5, -6.0), Vector3(5.0, 4.0, -12.0)],
	"ch_back": ["Church", Vector3(8.0, 3.0, -33.0), Vector3(0, 4.0, -21.0)],
	"ch_in": ["Church", Vector3(0.3, 1.7, -4.2), Vector3(0, 3.0, -22.0)],         # down the aisle to the altar
	"ch_altar": ["Church", Vector3(0.0, 1.9, -17.2), Vector3(0, 2.8, -23.0)],
	"ch_pews": ["Church", Vector3(-4.4, 1.7, -6.0), Vector3(-1.5, 1.0, -12.0)],
	"ch_vault": ["Church", Vector3(0.0, 1.7, -8.0), Vector3(0, 9.5, -14.0)],
	"ch_back_in": ["Church", Vector3(0.0, 2.2, -19.5), Vector3(0, 2.5, -3.0)],   # back toward the doors
	"ch_candles": ["Church", Vector3(3.0, 1.6, -15.8), Vector3(4.5, 1.0, -17.4)],
	"ch_window": ["Church", Vector3(-2.0, 2.5, -10.8), Vector3(-5.3, 3.2, -10.8)],
	"ice_front": ["IceCream", Vector3(1.5, 1.7, 9.5), Vector3(0, 2.6, -2.0)],
	"ice_air": ["IceCream", Vector3(9, 8, 12), Vector3(0, 3.0, -3.0)],
	"ice_in": ["IceCream", Vector3(0.2, 1.65, -0.9), Vector3(0, 1.4, -6.5)],
	"ice_in2": ["IceCream", Vector3(-3.8, 1.65, -1.2), Vector3(1.5, 1.2, -5.6)],
	"ice_in3": ["IceCream", Vector3(3.6, 1.65, -3.4), Vector3(-3, 1.6, -2.0)],
	"ice_counter": ["IceCream", Vector3(-1.0, 1.4, -3.4), Vector3(1.0, 1.0, -5.6)],
	"gro_aisle": ["Grocery", Vector3(-2.8, 1.6, -1.0), Vector3(-2.6, 1.0, -4.4)],
	"gro_cooler": ["Grocery", Vector3(2.0, 1.6, -1.2), Vector3(3.4, 1.1, -3.4)],
	"gro_behind": ["Grocery", Vector3(-2.8, 1.7, -6.6), Vector3(1.5, 1.2, -5.2)],
	"gro_counter": ["Grocery", Vector3(0.4, 1.6, -4.0), Vector3(0.8, 1.1, -5.2)],
	"gro_out": ["Grocery", Vector3(0.0, 1.7, 6.5), Vector3(0.0, 2.0, 0.0)],
	"mus_out": ["Music", Vector3(0.0, 1.9, 8.0), Vector3(0.0, 2.6, 0.0)],
	"mus_door": ["Music", Vector3(3.6, 1.7, 4.0), Vector3(1.6, 1.8, 0.0)],
	"mus_in": ["Music", Vector3(3.4, 1.7, -0.7), Vector3(-1.6, 1.3, -6.5)],
	"mus_left": ["Music", Vector3(1.4, 1.7, -3.2), Vector3(-5.0, 1.5, -3.6)],
	"mus_stage": ["Music", Vector3(1.2, 1.7, -3.4), Vector3(-2.6, 1.2, -8.4)],
	"mus_counter": ["Music", Vector3(1.3, 1.65, -4.2), Vector3(4.6, 1.2, -5.3)],
	"mus_behind": ["Music", Vector3(4.2, 1.7, -7.4), Vector3(-1.0, 1.2, -2.0)],
	"mus_front": ["Music", Vector3(0.2, 1.7, -6.6), Vector3(-0.6, 1.4, 0.0)],
	"mus_demo": ["Music", Vector3(-1.2, 1.6, -3.9), Vector3(-2.33, 0.6, -5.45)],
	"clo_in": ["Clothing", Vector3(0.0, 1.95, -0.7), Vector3(0.1, 1.5, -7.0)],
	"clo_left": ["Clothing", Vector3(0.6, 1.95, -3.0), Vector3(-4.2, 1.5, -4.2)],
	"clo_right": ["Clothing", Vector3(-0.6, 1.95, -2.6), Vector3(4.2, 1.5, -3.9)],
	"clo_counter": ["Clothing", Vector3(1.0, 1.95, -4.3), Vector3(2.0, 1.4, -6.6)],
	"clo_front": ["Clothing", Vector3(0.2, 1.95, -6.2), Vector3(0.0, 1.5, 0.0)],
	"clo_out": ["Clothing", Vector3(0.0, 1.8, 7.0), Vector3(0.0, 2.3, 0.0)],
	"lib_out": ["Library", Vector3(0.0, 2.0, 11.0), Vector3(0.0, 3.0, 0.0)],
	"lib_porch": ["Library", Vector3(2.6, 1.7, 3.6), Vector3(-0.4, 1.8, 0.0)],
	"lib_in": ["Library", Vector3(0.0, 1.65, -0.7), Vector3(0.0, 1.4, -7.0)],
	"lib_left": ["Library", Vector3(3.5, 1.7, -1.0), Vector3(-5.0, 1.2, -4.5)],
	"lib_right": ["Library", Vector3(-3.5, 1.7, -1.0), Vector3(5.0, 1.2, -4.5)],
	"lib_desk": ["Library", Vector3(0.0, 1.6, -5.2), Vector3(0.0, 1.0, -6.8)],
	"lib_behind": ["Library", Vector3(-1.2, 1.7, -8.2), Vector3(2.0, 1.2, -5.5)],
	"lib_table": ["Library", Vector3(-1.4, 1.3, -1.8), Vector3(-2.9, 0.9, -3.6)],
	"lib_ceiling": ["Library", Vector3(0.0, 1.6, -1.5), Vector3(0.0, 4.8, -5.0)],
	"hw_window": ["Hardware", Vector3(0.6, 1.6, -4.2), Vector3(-1.9, 1.4, 0.0)],
	"hw_signs": ["Hardware", Vector3(1.2, 1.5, -0.8), Vector3(-2.2, 2.6, -2.6)],
	"hw_calendar": ["Hardware", Vector3(0.4, 1.6, -1.8), Vector3(0.6, 1.5, -4.9)],   # the calendar clear of the pegboard
	"hw_back": ["Hardware", Vector3(-0.2, 1.5, -1.0), Vector3(0.6, 2.0, -5.0)],
	"hw_out": ["Hardware", Vector3(0.0, 1.7, 6.0), Vector3(0.0, 1.6, 0.0)],
	"po_side": ["Post", Vector3(-1.2, 1.6, -1.6), Vector3(3.5, 1.6, -1.2)],
	"po_side_out": ["Post", Vector3(7.5, 1.8, -1.2), Vector3(3.5, 1.6, -1.2)],
	"po_parcels": ["Post", Vector3(1.6, 1.4, -3.6), Vector3(1.95, 1.0, -5.6)],
	"hw_nails": ["Hardware", Vector3(-0.85, 1.6, -1.3), Vector3(-0.85, 0.75, -2.25)],
	"hw_ladder": ["Hardware", Vector3(0.6, 1.5, -2.0), Vector3(2.6, 1.2, -2.62)],
	"hw_register": ["Hardware", Vector3(1.9, 1.6, -4.3), Vector3(1.95, 1.05, -3.35)],
	"hw_shelf": ["Hardware", Vector3(0.6, 1.7, -2.4), Vector3(-1.4, 1.6, -4.6)],
	"diner_register": ["Diner", Vector3(-3.2, 1.9, -5.6), Vector3(-3.25, 1.2, -4.6)],
	"rec_in": ["Records", Vector3(0.2, 1.65, -0.5), Vector3(0.4, 1.3, -4.6)],
	"rec_left": ["Records", Vector3(0.6, 1.6, -1.2), Vector3(-2.8, 1.5, -2.8)],
	"rec_counter": ["Records", Vector3(0.3, 1.6, -1.9), Vector3(1.6, 1.4, -4.4)],
	"rec_door": ["Records", Vector3(0.0, 1.5, -1.5), Vector3(0.0, 0.0, 0.4)],
	"rec_out": ["Records", Vector3(0.0, 1.7, 5.5), Vector3(0.0, 1.5, 0.0)],
}


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	var root := get_parent()
	while root.get_node_or_null("World") == null:
		await get_tree().process_frame
	var w: World = root.get_node("World")
	while w.road == null:
		await get_tree().process_frame
	w.keep_town = true
	w._stream(World.TOWN)
	var t0 := Time.get_ticks_msec()
	while w.town == null:
		if Time.get_ticks_msec() - t0 > 600000:
			push_error("QA TOWN: the town never streamed in")
			get_tree().quit(1)
			return
		await get_tree().process_frame
	if "--event" in OS.get_cmdline_user_args():   # tonight's weather, e.g. `--event fog`
		GameState.n.event = OS.get_cmdline_user_args()[OS.get_cmdline_user_args().find("--event") + 1]
		for l in w.find_children("*", "Node", true, false).filter(func(x): return x is SnowLook):
			l.settle()   # and the snow already looks like it
	if "--perf-route" in OS.get_cmdline_user_args():   # stood, walked and driven through
		var route: Node = load("res://tools/perf_route.gd").new()
		add_child(route)
		await route.run(w)
		get_tree().quit(0)
		return
	if "--perf-town" in OS.get_cmdline_user_args():
		await _perf_town(w)
		get_tree().quit(0)
		return
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):   # the HUD, tutorial card and the hands' overlay
		c.visible = false
	var cam := Camera3D.new()
	cam.fov = 70.0
	w.town.add_child(cam)
	cam.current = true
	if "--qa-gas" in OS.get_cmdline_user_args():
		await _gas_views(w, cam)
		get_tree().quit(0)
		return
	if "--qa-town-life" in OS.get_cmdline_user_args():
		await _life_views(w, cam)
		get_tree().quit(0)
		return
	if "--qa-pets" in OS.get_cmdline_user_args():
		await _pet_views(w, cam)
		get_tree().quit(0)
		return
	if "--qa-ski" in OS.get_cmdline_user_args():
		var ski: Node = load("res://tools/qa_ski.gd").new()
		ski.dir = dir
		add_child(ski)
		await ski.run(w, cam)
		get_tree().quit(0)
		return
	if "--qa-garage" in OS.get_cmdline_user_args():
		var bay: Node = load("res://tools/qa_garage.gd").new()
		bay.dir = dir
		add_child(bay)
		await bay.run(w)
		get_tree().quit(0)
		return
	if "--qa-signs" in OS.get_cmdline_user_args():
		await _sign_views(cam)
		get_tree().quit(0)
		return
	if "--qa-browse" in OS.get_cmdline_user_args():
		await _browse_views(w, cam)
		get_tree().quit(0)
		return
	if "--qa-air" in OS.get_cmdline_user_args():
		await _air_views(w, cam)
		get_tree().quit(0)
		return
	if "--qa-routines" in OS.get_cmdline_user_args():
		await _routine_views(w, cam)
		get_tree().quit(0)
		return
	if "--qa-traffic" in OS.get_cmdline_user_args():
		await _traffic_views(w, cam)
		get_tree().quit(0)
		return
	if "--qa-river-probe" in OS.get_cmdline_user_args():
		var probe: Node = load("res://tools/qa_river_probe.gd").new()
		add_child(probe)
		await probe.run(w, dir)
		get_tree().quit(0)
		return
	if "--qa-rivers" in OS.get_cmdline_user_args():
		await _river_views(w, cam)
		get_tree().quit(0)
		return
	if "--qa-snow" in OS.get_cmdline_user_args():
		await _snow_views(w, cam)
		get_tree().quit(0)
		return
	if OS.get_environment("QA_SHOP_AT") != "":
		await _shop_at(w, cam)
		get_tree().quit(0)
		return
	if OS.get_environment("QA_SKI") == "runs":   # the ski hill mended and running (ski_hill.gd)
		SkiHill.book().merge({"fitted": SkiHill.PARTS.duplicate(), "chair": true, "runs": true}, true)
		w.road.ski.reset()
	for hs in (OS.get_environment("QA_HOURS") if OS.get_environment("QA_HOURS") != "" else "17,21").split(","):
		var h := float(hs)
		if GameState.n.get("event", "") == "blizzard":   # a held clock has no whiteout (sky.gd)
			NightClock.set_hour(h)
		else:
			NightClock.hold = h
		for pre in OS.get_environment("QA_HIDE").split(",", false):   # debugging: hide road and town meshes by name prefix
			for mi in w.road.find_children(pre + "*", "MeshInstance3D", true, false) + w.town.find_children(pre + "*", "MeshInstance3D", true, false):
				mi.visible = false
		for k in ROAD_VIEWS:
			if OS.get_environment(ONLY_ENV) == "" or not (k in OS.get_environment(ONLY_ENV).split(",")):
				continue
			var e2: Vector2 = ROAD_VIEWS[k][0]
			var l2: Vector2 = ROAD_VIEWS[k][1]
			var up := 30.0 if k.ends_with("aerial") else 1.7
			var eye := w.road.to_global(Vector3(e2.x, _ground(w, w.road.to_global(Vector3(e2.x, 0, e2.y))) + up, e2.y))
			var look := w.road.to_global(Vector3(l2.x, _ground(w, w.road.to_global(Vector3(l2.x, 0, l2.y))) + 0.8, l2.y))
			cam.look_at_from_position(eye, look, Vector3.UP)
			var rv := get_viewport().get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(rv, true)
			var gpu := 0.0
			for i in 60:
				await get_tree().process_frame
				if i >= 30:
					gpu += RenderingServer.viewport_get_measured_render_time_gpu(rv) / 30.0
			var rp := "%s/road_%s_%d.png" % [dir, k, int(h)]
			for px in OS.get_environment("QA_PICK").split(";", false):   # debugging: what lies under these pixels, in road space
				var xy := px.split(",")
				var sp := Vector2(float(xy[0]), float(xy[1]))
				var q := PhysicsRayQueryParameters3D.create(cam.project_ray_origin(sp), cam.project_ray_origin(sp) + cam.project_ray_normal(sp) * 200.0)
				var hit: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(q)
				if hit:
					print("QA PICK ", px, " ", hit.collider.name, " road ", w.road.to_local(hit.position))
			get_viewport().get_texture().get_image().save_png(rp)
			print("QA TOWN saved %s, render gpu %.2f ms" % [rp, gpu])
		if "signs" in OS.get_environment(ONLY_ENV).split(","):   # every road sign (build_road_signs.py), its front and its back
			for n in w.road.find_children("SignAt_*", "Node3D", true, false):
				for side in ["front", "back"]:
					var at: Vector3 = n.global_position + n.global_basis.z.normalized() * (6.0 if side == "front" else -6.0) + n.global_basis.x.normalized() * 1.2
					at.y = maxf(_ground(w, at), n.global_position.y - 1.0) + 1.7
					cam.look_at_from_position(at, n.global_position + Vector3.UP * 1.6, Vector3.UP)
					for i in 30:
						await get_tree().process_frame
					get_viewport().get_texture().get_image().save_png("%s/%s_%s_%d.png" % [dir, n.name, side, int(h)])
		for k in VIEWS:
			if OS.get_environment(ONLY_ENV) != "" and not (k in OS.get_environment(ONLY_ENV).split(",")):
				continue
			cam.look_at_from_position(w.town.to_global(VIEWS[k][0]), w.town.to_global(VIEWS[k][1]), Vector3.UP)
			var vp := get_viewport().get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(vp, true)
			var ms := Vector2.ZERO
			for i in 60:
				await get_tree().process_frame
				if i >= 30:
					ms += Vector2(RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp)) / 30.0
			var path := "%s/town_%s_%d.png" % [dir, k, int(h)]
			get_viewport().get_texture().get_image().save_png(path)
			print("QA TOWN saved %s, render cpu %.2f gpu %.2f ms" % [path, ms.x, ms.y])
		if "damp" in OS.get_environment(ONLY_ENV).split(","):   # the damp spots under the lamps (reflections.gd), each from eye level
			for zone: Node3D in [w.town, w.road]:
				var spots := zone.find_children("Damp*", "MeshInstance3D", false, false)
				for i in range(0, spots.size(), 3):
					var at: Vector3 = spots[i].global_position
					var lamp: Vector4 = spots[i].material_override.get_shader_parameter("glint_at")[0]
					var back := ((at - Vector3(lamp.x, at.y, lamp.z)) * Vector3(1, 0, 1)).normalized()
					if back == Vector3.ZERO:
						back = Vector3.BACK
					cam.look_at_from_position(at + back * 5.0 + Vector3.UP * 1.7, at + Vector3.UP * 0.2, Vector3.UP)   # the lamp behind the spot, as it is mirrored
					for f in 30:
						await get_tree().process_frame
					get_viewport().get_texture().get_image().save_png("%s/damp_%s_%d_%d.png" % [dir, zone.name, i, int(h)])
					print("QA TOWN damp ", zone.name, " ", i, " at ", at)
		for k in SHOP_VIEWS:
			if OS.get_environment(ONLY_ENV) != "" and not (k in OS.get_environment(ONLY_ENV).split(",")):
				continue
			var shop: Node3D = w.town.find_child(SHOP_VIEWS[k][0], true, false)
			if shop == null:
				continue
			if k.begins_with("garage") and not shop.garage.qa_open:   # the wagon parked inside, and Dell there
				shop.garage.qa_open = true
				var wagon := get_tree().get_first_node_in_group("player_car") as VehicleBody3D
				var spot: Node3D = shop.garage._spot
				wagon.global_transform = Transform3D(spot.global_basis.orthonormalized(), spot.global_position + Vector3.UP * 0.5)
				wagon.linear_velocity = Vector3.ZERO
				(get_tree().get_first_node_in_group("player") as Node3D).global_position = shop.to_global(Vector3(-5.0, 0.6, -1.0))
				await get_tree().create_timer(4.0).timeout
			cam.look_at_from_position(shop.to_global(SHOP_VIEWS[k][1]), shop.to_global(SHOP_VIEWS[k][2]), Vector3.UP)
			for i in 30:
				await get_tree().process_frame
			var path := "%s/town_%s_%d.png" % [dir, k, int(h)]
			get_viewport().get_texture().get_image().save_png(path)
			print("QA TOWN saved ", path)
			await _pick(cam)
	get_tree().quit(0)


## `QA_PICK=x,y` (parts of the picture): every surface the view's ray at that spot goes through, nearest first, with its mesh and
## material. For finding whose snow or wall it is that shows where it should not.
func _pick(cam: Camera3D) -> void:
	var q := OS.get_environment("QA_PICK").split_floats(",", false)
	if q.size() < 2:
		return
	var at := Vector2(q[0], q[1]) * get_viewport().get_visible_rect().size
	var from := cam.project_ray_origin(at)
	var hits := _through(from, from + cam.project_ray_normal(at) * 60.0, true)
	for h in hits.slice(0, 8):
		print("QA PICK %.2f m %s" % [h[0], h[1]])
	if hits.size() > 1:   # and straight down through the second one (the first is the snow ring, flat until its shader drapes it), hidden meshes too
		var p: Vector3 = hits[1][2]
		print("QA PICK ground map's snow at %s: %.3f" % [p, SnowTrails.inst.ground_at(p.x, p.z)])
		for h in _through(p + Vector3.UP, p + Vector3.DOWN, false):
			print("QA PICK under %s" % h[1])
	var tone := func() -> Color:   # that spot as it is on the screen
		for _i in 3:
			await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var px := Vector2i(Vector2(q[0], q[1]) * Vector2(im.get_size()))
		var sum := Color(0, 0, 0)
		for k in 49:
			var c := im.get_pixelv(px + Vector2i(k % 7 - 3, k / 7 - 3))
			sum += c / 49.0
		return sum
	var whole: Color = await tone.call()
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):   # and what is really drawn there, shaders and all: each hidden in turn
		if not g.is_visible_in_tree() or not (g.global_transform * g.get_aabb()).grow(1.0).intersects_segment(from, hits[0][2] + (hits[0][2] - from).normalized() * 6.0 if not hits.is_empty() else from):
			continue
		g.visible = false
		var c: Color = await tone.call()
		g.visible = true
		if absf(c.r - whole.r) + absf(c.g - whole.g) + absf(c.b - whole.b) > 0.06:
			print("QA PICK drawn there: %s, %s without it %s" % [g.get_path(), whole, c])


func _through(from: Vector3, to: Vector3, seen: bool) -> Array:
	var hits := []
	for mi: MeshInstance3D in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		if (seen and not mi.is_visible_in_tree()) or mi.mesh == null:
			continue
		var inv := mi.global_transform.affine_inverse()
		if not mi.mesh.get_aabb().grow(0.01).intersects_segment(inv * from, inv * to):
			continue
		for s in mi.mesh.get_surface_count():
			var tm := TriangleMesh.new()
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ix = arr[Mesh.ARRAY_INDEX]
			var faces := PackedVector3Array()
			for i in (ix.size() if ix else v.size()):
				faces.append(v[ix[i]] if ix else v[i])
			tm.create_from_faces(faces)
			var h := tm.intersect_segment(inv * from, inv * to)
			if h:
				var p: Vector3 = mi.global_transform * h.position
				var m := mi.get_active_material(s)
				hits.append([p.distance_to(from), "%s surface %d (%s, %s) at %s" % [mi.get_path(), s, m.resource_name if m else "", m.resource_path if m else "", p], p])
	hits.sort_custom(func(a, b): return a[0] < b[0])
	return hits


## `QA_SHOP_AT="name|Grocery|x,y,z|x,y,z;..."`: any eye and look-at in a shop's own space, at 5 PM (or `QA_SHOP_HOUR`), as name.png (`QA_REACH=45,120`: with the sun's shadows to each). The keeper
## stands at the first eye of each shop, so its clerk is at work.
func _shop_at(w: World, cam: Camera3D) -> void:
	NightClock.hold = float(OS.get_environment("QA_SHOP_HOUR")) if OS.get_environment("QA_SHOP_HOUR") != "" else 17.0
	var last := ""
	for spec in OS.get_environment("QA_SHOP_AT").split(";", false):
		var f := spec.strip_edges().split("|")
		var shop: Node3D = w.town.find_child(f[1], true, false)
		var e := f[2].split_floats(",")
		var l := f[3].split_floats(",")
		var eye := shop.to_global(Vector3(e[0], e[1], e[2]))
		if f[1] != last:
			last = f[1]
			(get_tree().get_first_node_in_group("player") as Node3D).global_position = Vector3(eye.x, shop.global_position.y + 0.6, eye.z)
			await get_tree().create_timer(2.0).timeout
		cam.look_at_from_position(eye, shop.to_global(Vector3(l[0], l[1], l[2])), Vector3.UP)
		for i in 90:   # the daylight eases in and out at the door
			await get_tree().process_frame
		for r in OS.get_environment("QA_REACH").split_floats(",", false):   # the sun's shadows at each reach: a picture and what it costs
			NightSky.day_reach = r
			for wl in get_tree().get_nodes_in_group("wall_lights"):   # reach 0: without the lights on the fronts (town.gd)
				wl.visible = r > 0.0
			var rid := get_viewport().get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(rid, true)
			for i in 60:
				await get_tree().process_frame
			var gpu := 0.0
			var cpu := 0.0
			for i in 120:
				await get_tree().process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid) / 120.0
				cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid) / 120.0
			print("QA REACH %s %d m: gpu %.2f ms, render cpu %.2f ms" % [f[0], int(r), gpu, cpu])
			get_viewport().get_texture().get_image().save_png("%s/%s_%03d.png" % [dir, f[0], int(r)])
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, f[0]])
		print("QA TOWN saved ", f[0])


## A walk, a bear and a tyre on the town's snowy ground and on the road's hillside, each shot close and low at 4 PM.
func _snow_views(w: World, cam: Camera3D) -> void:
	var st := SnowTrails.inst
	var np := get_tree().root.find_child("NpcPrints", true, false) as NpcPrints
	st.flush()
	NightClock.hold = float(OS.get_environment("QA_SNOW_HOUR")) if OS.get_environment("QA_SNOW_HOUR") != "" else 16.0
	var rp: Array = w.road.path
	var k := rp.size() / 3
	var r: Vector3 = (rp[k + 1] - rp[k - 1]).cross(Vector3.UP).normalized()
	var fwd: Vector3 = (rp[k + 1] - rp[k - 1]).normalized()
	var hill := Vector3.INF
	for lat in [6.0, -6.0, 8.0, -8.0, 10.0, -10.0]:
		var p: Vector3 = rp[k] + r * lat
		var g := st.ground_at(p.x, p.z)
		if not is_nan(g):
			hill = Vector3(p.x, g, p.z)
			break
	var t: Transform3D = w.town.global_transform
	var spots := {}
	var open := _open_snow(st, t)
	if open != Vector3.INF:
		spots["town"] = [open, t.basis * Vector3.FORWARD]
	if hill != Vector3.INF:
		spots["road"] = [hill, fwd]
	for sp in [["spurbank", Vector2(-33.34, 178.76)], ["spurside", Vector2(-38.39, 176.86)]]:   # Pine Hollow's bank and the hill beside it (build_road.py side roads)
		var q: Vector3 = w.road.to_global(Vector3(sp[1].x, 0, sp[1].y))
		var gq := st.ground_at(q.x, q.z)
		if not is_nan(gq):
			spots[sp[0]] = [Vector3(q.x, gq, q.z), (w.road.global_transform.basis * Vector3(-0.352, 0, 0.936)).normalized()]
		else:
			print("QA SNOW %s: no ground map there" % sp[0])
	for sp in [["gasdrift", "clay_gas", 0.4], ["cliffs", "village_cliffs", 1.0], ["bowl", "village_bowl", 1.0]]:   # the snow in the clay models' maps
		var on := SnowLook.clay_spot(w.road if String(sp[1]).begins_with("village") else w.town, sp[1], sp[2])
		if on == Vector3.INF:
			print("QA SNOW %s: none in the ground map" % sp[0])
		else:
			spots[sp[0]] = [on, t.basis * Vector3.FORWARD]
	if open != Vector3.INF:   # clay people really walking: the prints are their own feet's, set down by their own gait
		var f0: Vector3 = (t.basis * Vector3.FORWARD).normalized()
		var s0 := f0.cross(Vector3.UP)
		var o := open + f0 * 9.0   # past the stamped rows
		for e in [["farmer", -0.6], ["yeti", 0.6]]:
			var g := Guest.new()
			g.data = {"look": {"tripo": e[0], "costume": e[0] if e[0] == "yeti" else "", "coat": 0x3F5E4A}, "key": e[0]}
			w.add_child(g)
			g.build()
			g.path = [o + s0 * e[1] - f0 * 2.5, o + s0 * e[1] + f0 * 2.5]
			for i in 2:
				var y := st.ground_at(g.path[i].x, g.path[i].z)
				g.path[i].y = o.y if is_nan(y) else y
			g.global_position = g.path[0]
			for i in 60 * 9:
				if g.path_walk(1.0 / 60.0, 0.9):
					break
				await get_tree().process_frame
		for ev in ["clear", "fog"]:
			GameState.n.event = ev
			NightClock.hold = 17.0 if ev == "clear" else 21.0
			cam.look_at_from_position(o - f0 * 2.6 + Vector3.UP * 1.5, o + f0 * 0.6, Vector3.UP)
			for i in 240 if ev == "fog" else 30:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("%s/snow_people_%s.png" % [dir, ev])
		GameState.n.event = "clear"
		NightClock.hold = 17.0
	for where in spots:
		var c: Vector3 = spots[where][0]
		var f: Vector3 = spots[where][1]
		f = Vector3(f.x, 0, f.z).normalized()
		var side := f.cross(Vector3.UP)
		var yaw := atan2(-f.x, -f.z)
		var n := 0
		for j in 12:
			var s := -1.0 if j % 2 else 1.0
			var at := c + f * (j * 0.42 - 2.4) + side * 0.16 * s
			n += 1 if np.print_at("boot", at.x, at.z, yaw, s) else 0
			var b := c + f * (j * 0.5 - 2.6) - side * 0.9 + side * 0.15 * s
			np.print_at("bear_f", b.x, b.z, yaw, s)
		var a := c + side * 1.2 - f * 3.0
		st.press_tyre(Vector2(a.x, a.z), Vector2(a.x + f.x * 6.0, a.z + f.z * 6.0), 0.0)
		var a2 := a + side * 1.5
		st.press_tyre(Vector2(a2.x, a2.z), Vector2(a2.x + f.x * 6.0, a2.z + f.z * 6.0), 0.0)
		print("QA SNOW %s: %d of 12 boot prints dented the snow at %s" % [where, n, c])
		for v in [["low", c - f * 3.6 + side * 0.4 + Vector3.UP * 1.1, c + f * 1.0], ["top", c - f * 1.0 + Vector3.UP * 3.2, c + f * 0.8]]:
			cam.global_position = v[1]
			cam.look_at(v[2], Vector3.UP)
			for i in 30:
				await get_tree().process_frame
			var path := "%s/snow_%s_%s.png" % [dir, where, v[0]]
			get_viewport().get_texture().get_image().save_png(path)
			print("QA TOWN saved ", path)
			if v[0] == "low":   # the same without the dented ring, to see what it adds and that its edges blend in
				st.set_process(false)
				st.ring.visible = false
				RenderingServer.global_shader_parameter_set("snow_ring", Vector4.ZERO)
				for i in 10:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(path.replace("_low", "_noring"))
				st.set_process(true)


## `--qa-rivers`: both rivers' banks with boot trails over them, the village's bridges, stone paths and falls, the town's falls (river_<view>.png).
func _river_views(w: World, cam: Camera3D) -> void:
	var st := SnowTrails.inst
	st.flush()
	var np := get_tree().root.find_child("NpcPrints", true, false) as NpcPrints
	NightClock.hold = float(OS.get_environment("QA_SNOW_HOUR")) if OS.get_environment("QA_SNOW_HOUR") != "" else 16.0
	var v := func(deg: float, r: float, y: float) -> Vector3: return w.road.to_global(Vector3(80, -19, 166) + Vector3(sin(deg_to_rad(deg)) * r, y, cos(deg_to_rad(deg)) * r))
	var t := func(x: float, y: float, z: float) -> Vector3: return w.town.to_global(Vector3(x, y, z))
	for trail in [[v.call(100.0, 50.0, 0.0), v.call(109.5, 47.0, 0.0)], [v.call(125.0, 47.0, 0.0), v.call(114.5, 47.0, 0.0)], [t.call(30.0, 0, -22.0), t.call(41.0, 0, -22.0)], [t.call(28.0, 0, -12.0), t.call(40.0, 0, -12.0)], [t.call(45.0, 0, 34.0), t.call(66.0, 0, 34.0)]]:
		var d: Vector3 = trail[1] - trail[0]
		var f := Vector3(d.x, 0, d.z).normalized()
		var n := 0
		var all := int(Vector2(d.x, d.z).length() / 0.42)
		for j in all:
			var s := -1.0 if j % 2 else 1.0
			var at: Vector3 = trail[0] + f * j * 0.42 + f.cross(Vector3.UP) * 0.14 * s
			n += int(np.print_at("keeper", at.x, at.z, atan2(-f.x, -f.z), s))
		print("QA RIVERS %d of %d prints" % [n, all])
	var views := {
		"v_bank": [v.call(103.0, 50.0, 2.6), v.call(112.0, 46.0, 1.4)], "v_bank2": [v.call(119.0, 50.5, 2.6), v.call(111.0, 45.0, 1.4)], "v_low": [v.call(107.5, 44.0, 2.9), v.call(112.5, 52.0, 2.0)],
		"v_bridge": [v.call(106.0, 33.5, 2.8), v.call(112.5, 39.5, 1.6)], "v_bridge_end": [v.call(103.8, 41.8, 2.3), v.call(107.5, 39.0, 1.6)], "v_bridge_far": [v.call(120.0, 42.0, 2.3), v.call(116.5, 39.0, 1.6)],
		"v_fallsbridge": [v.call(101.0, 58.0, 3.6), v.call(107.0, 63.0, 2.8)], "v_fallsbridge2": [v.call(123.0, 57.0, 3.6), v.call(118.5, 63.0, 2.8)],
		"v_falls": [v.call(108.0, 44.0, 3.2), v.call(112.0, 62.0, 8.0)], "v_falls_near": [v.call(106.0, 53.0, 3.4), v.call(112.0, 61.0, 5.0)],
		"v_path": [v.call(97.0, 38.5, 2.9), v.call(80.0, 38.0, 1.2)], "v_path2": [v.call(76.0, 38.5, 2.9), v.call(60.0, 40.0, 1.2)], "v_path3": [v.call(84.0, 37.0, 2.8), v.call(82.0, 30.0, 0.8)], "v_path_bridge": [v.call(99.0, 39.2, 2.8), v.call(108.0, 39.0, 1.4)], "v_path_south": [v.call(127.0, 39.0, 2.9), v.call(140.0, 37.0, 1.2)], "v_air": [v.call(70.0, 14.0, 30.0), v.call(96.0, 42.0, 0.0)],
		"t_bank": [t.call(30.0, 1.7, -24.5), t.call(39.0, -0.2, -20.0)], "t_bank2": [t.call(28.0, 1.7, -14.5), t.call(37.0, -0.2, -9.0)], "t_up": [t.call(44.0, 5.0, -48.0), t.call(50.0, 0, -62.0)], "t_falls_near": [t.call(51.0, 1.6, -70.0), t.call(50.0, 2.0, -80.0)], "v_bridge_low": [v.call(107.0, 35.5, 1.6), v.call(108.2, 39.0, 1.4)], "v_bridge_low2": [v.call(117.5, 35.8, 1.9), v.call(116.2, 39.0, 1.4)], "v_bench": [v.call(107.8, 53.0, 3.2), v.call(105.8, 55.5, 2.6)], "v_fallsend": [v.call(104.5, 60.0, 3.2), v.call(107.0, 63.0, 2.4)], "v_fallsend2": [v.call(119.0, 59.5, 3.2), v.call(117.0, 63.0, 2.4)], "t_mouth": [t.call(36.0, 2.6, 6.0), t.call(42.0, -0.4, 20.0)],
		"t_prints": [t.call(27.6, 1.7, -13.6), t.call(29.6, 0, -11.9)], "t_prints2": [t.call(29.0, 1.7, -23.4), t.call(31.0, 0, -21.9)], "t_shelf": [t.call(30.0, 1.5, -11.0), t.call(32.2, -0.3, -12.3)], "t_pond": [t.call(47.0, 1.5, 35.6), t.call(50.0, -0.2, 33.8)], "t_falls": [t.call(55.0, 2.4, -66.0), t.call(50.0, 1.6, -80.0)], "t_air": [t.call(20.0, 16.0, -28.0), t.call(40.0, 0, -20.0)]}
	for k in views:
		if OS.get_environment(ONLY_ENV) != "" and not (k in OS.get_environment(ONLY_ENV).split(",")):
			continue
		cam.look_at_from_position(views[k][0], views[k][1], Vector3.UP)
		for i in 90 if "falls" in k else 40:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/river_%s.png" % [dir, k])
	print("QA RIVERS done")


## The town spot nearest the street with open snow 8 m long and 5 m wide (along town -z), and nothing over it.
func _open_snow(st: SnowTrails, t: Transform3D) -> Vector3:
	var space := get_viewport().world_3d.direct_space_state
	var best := Vector3.INF
	for gz in range(-40, 21, 2):
		for gx in range(-16, 100, 2):
			var c := Vector2(gx, gz)
			if best != Vector3.INF:
				var bl := t.affine_inverse() * best
				if c.length() > Vector2(bl.x, bl.z).length():
					continue
			var ok := true
			for dz in [-4.0, -2.0, 0.0, 2.0, 4.0]:
				for dx in [-2.5, -1.25, 0.0, 1.25, 2.5]:
					var p := t * Vector3(gx + dx, 0, gz + dz)
					var g := st.ground_at(p.x, p.z)
					if is_nan(g) or not space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, g + 3.0, p.z), Vector3(p.x, g + 0.08, p.z))).is_empty():
						ok = false
						break
				if not ok:
					break
			if ok:
				var p0 := t * Vector3(gx, 0, gz)
				best = Vector3(p0.x, st.ground_at(p0.x, p0.z), p0.z)
	return best


## The ground's height at world (x, z), from the colliders (the road's own space has no height map here).
func _ground(w: World, p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 300.0, p.z), Vector3(p.x, -100.0, p.z))
	var hit := w.road.get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position.y as float) if not hit.is_empty() else 10.0


## `--qa-gas`: the wagon parked at Hollis pump A with the nozzle in its filler (as gas_station.gd check() parks it), shot
## from the street, the island, the filler and above at 1 PM and 9 PM, as gas_<view>_<hour>.png.
func _gas_views(w: World, cam: Camera3D) -> void:
	var gas: Node3D = w.town.find_child("Gas", true, false)
	var car := get_tree().get_first_node_in_group("player_car") as RigidBody3D
	var o: Vector3 = gas.to_local(gas._out("A"))
	var lane := Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0))
	car.global_transform = Transform3D(gas.global_basis * lane, gas.to_global(Vector3(o.x - gas.FILLER.z, 1.0, 5.2)))
	car.linear_velocity = Vector3.ZERO
	for _k in 90:
		await get_tree().physics_frame
	gas._key = "A"
	gas._car = car
	gas._nozzle_in()
	gas._key = ""   # keeps the nozzle in without _process pumping
	gas._show("A", 23.4, 12)
	var f := car.to_global(gas.FILLER)
	var views := {
		"front": [gas.to_global(Vector3(0, 2.0, 20)), gas.to_global(Vector3(0, 3.5, 0))],
		"island": [gas.to_global(Vector3(o.x + 3, 2.6, 12)), gas.to_global(o + Vector3(0, -0.6, 0))],
		"nozzle": [f + car.global_basis.z * 1.4 + car.global_basis.x * 0.9 + Vector3.UP * 0.4, f],
		"air": [gas.to_global(Vector3(0, 18, 16)), gas.to_global(Vector3(0, 0, 2))],
		"approach": [w.town.to_global(Vector3(-62, 1.6, 1.6)), w.town.to_global(Vector3(-30, 2.0, 9))],   # driving in off the mountain
		"kerb": [gas.to_global(Vector3(-9, 1.2, 15.5)), gas.to_global(Vector3(-1, 0, 13))],   # the forecourt's edge on the road
	}
	for h in [13.0, 21.0]:
		NightClock.hold = h
		for k in views:
			cam.look_at_from_position(views[k][0], views[k][1], Vector3.UP)
			for i in 30:
				await get_tree().process_frame
			var path := "%s/gas_%s_%d.png" % [dir, k, int(h)]
			get_viewport().get_texture().get_image().save_png(path)
			print("QA GAS saved ", path)


## `-- --inn --qa-town <dir> --qa-pets`: the pet shop's animals and Poppy (scripts/pet_shop.gd), each view a few moments apart.
func _pet_views(w: World, cam: Camera3D) -> void:
	NightClock.hold = 16.0
	var s: PetShop = w.town.get_node("Pets/PetShop")
	var keeper := get_tree().get_first_node_in_group("player") as Node3D
	keeper.set_physics_process(false)
	var stand := func(p: Vector3): keeper.global_position = s.to_global(p)
	stand.call(Vector3(-4.1, 0.1, -1.2))
	while s.poppy.is_empty() or not s._todo.is_empty():
		await get_tree().process_frame
	s.poppy.rig.root.visible = true
	var shot := func(name: String, eye: Vector3, at: Vector3, fov := 60.0):
		cam.fov = fov
		cam.look_at_from_position(s.to_global(eye), s.to_global(at), Vector3.UP)
		for _i in 3:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/pets_%s.png" % [dir, name])
		print("QA TOWN saved ", name)
	var run := func(secs: float, at: Vector3):
		for i in int(secs * 30.0):
			s.step(1.0 / 30.0, at)
	s.set_process(false)
	var far := Vector3(-4.1, 0.1, 2.0)
	stand.call(far)
	await shot.call("room", Vector3(-4.1, 1.7, -0.9), Vector3(0.6, 0.9, -5.0), 70.0)
	for i in 6:
		run.call(3.7, far)
		await shot.call("pups%d" % i, Vector3(-0.55, 1.35, -2.35), Vector3(-0.55, 0.2, -4.1), 50.0)
	for i in 3:
		run.call(2.9, far)
		await shot.call("buns%d" % i, Vector3(2.05, 1.35, -2.35), Vector3(2.05, 0.2, -4.1), 50.0)
	for i in 4:
		run.call(3.3, far)
		await shot.call("kits%d" % i, Vector3(1.2, 1.2, -2.9), Vector3(1.5, 0.75, -1.25), 50.0)
	await shot.call("fish", Vector3(-3.4, 1.5, -7.2), Vector3(-3.4, 1.35, -8.6), 55.0)
	await shot.call("birds", Vector3(1.5, 1.5, -7.3), Vector3(1.5, 1.25, -8.5), 50.0)
	await shot.call("macaw", Vector3(-4.3, 1.6, -2.4), Vector3(-5.2, 1.4, -3.0), 45.0)
	await shot.call("bath", Vector3(1.2, 1.4, -5.3), Vector3(2.0, 0.8, -6.35), 50.0)
	var near := PetShop.PUP_PEN + Vector3(0.1, 0, 1.25)
	for i in 400:
		run.call(0.04, near)
		if s.pups.filter(func(u): return u.get("up", false)).size() == 2:
			break
	run.call(0.5, near)
	await shot.call("greet", near + Vector3(0, 1.5, 0), PetShop.PUP_PEN + Vector3(0, 0.3, 0.1), 65.0)
	await shot.call("greet_side", PetShop.PUP_PEN + Vector3(-1.9, 0.7, 1.0), PetShop.PUP_PEN + Vector3(0, 0.3, 0.4), 45.0)
	for stop in PetShop.ROUND.size():   # Poppy at each of her stops
		s.poppy.at = PetShop.ROUND[stop][1]
		s.poppy.yaw = PetShop.ROUND[stop][2]
		s.poppy.way = []
		s.poppy.stop = stop
		s.poppy.t = 30.0
		run.call(2.6, far)
		var yaw: float = PetShop.ROUND[stop][2]
		var side := Basis(Vector3.UP, yaw) * Vector3(1.5, 1.35, 0.35)
		await shot.call("poppy%d_%s" % [stop, PetShop.ROUND[stop][0]], s.poppy.at + side, s.poppy.at + Basis(Vector3.UP, yaw) * Vector3(0, 0.95, 0.25), 65.0)
	s.poppy.t = 0.0
	run.call(2.2, far)
	await shot.call("poppy_walk", s.poppy.at + Vector3(1.2, 1.3, 1.9), s.poppy.at + Vector3(0, 0.9, 0), 55.0)


func _life_views(w: World, cam: Camera3D) -> void:
	var life := w.town.get_node("Life") as TownLife
	var keeper := get_tree().get_first_node_in_group("player") as Node3D
	NightClock.hold = 17.0
	for kind in TownFolk.CLERKS:
		if OS.get_environment(ONLY_ENV) != "" and not (kind in OS.get_environment(ONLY_ENV).split(",")):
			continue
		var at := life.to_world(kind + "_clerk")
		var front := life.to_world(kind + ("_door_out" if kind in ["gas", "garage"] else "_counter"))
		keeper.global_position = life.to_world(kind + "_door_out") + Vector3(0, 0.3, 0)
		for _k in 20:
			await get_tree().physics_frame
		var fwd := Vector3(front.x - at.x, 0, front.z - at.z).normalized()
		var side := fwd.cross(Vector3.UP)
		for v in [["clerk", front + Vector3(0, 1.6, 0), at + Vector3(0, 1.1, 0)],
				["clerkfeet", at + side * 1.0 + fwd * 0.4 + Vector3(0, 0.45, 0), at + Vector3(0, 0.15, 0)],
				["clerktop", at + fwd * 1.5 + Vector3(0, 2.4, 0), at]]:
			cam.look_at_from_position(v[1], v[2], Vector3.UP)
			for _i in 20:
				await get_tree().process_frame
			var p := "%s/%s_%s.png" % [dir, v[0], kind]
			get_viewport().get_texture().get_image().save_png(p)
			print("QA TOWN saved ", p)
	for kind in TownFolk.CLERKS:   # each shop's door sign, Open at 5 PM; the bakery's Closed after midnight too
		if kind in ["gas", "garage"] or (OS.get_environment(ONLY_ENV) != "" and not (kind in OS.get_environment(ONLY_ENV).split(","))):
			continue
		var door := life.to_world(kind + "_door_out")
		var inn := life.to_world(kind + "_door_in")
		for h in ([17.0, 24.5] if kind == "bakery" else [17.0]):
			NightClock.hold = h
			keeper.global_position = door + (door - inn).normalized() * 4.0 + Vector3(0, 0.3, 0)
			var sg: Node3D = w.town.get_children().filter(func(n): return n.get("kind") == kind)[0].sign
			cam.look_at_from_position(sg.global_position + (door - inn).normalized() * 1.8 + Vector3(0, 0.15, 0), sg.global_position - Vector3(0, 0.25, 0), Vector3.UP)
			for _i in 60:
				await get_tree().physics_frame
			var p := "%s/sign_%s_%s.png" % [dir, kind, "open" if h < 24.0 else "closed"]
			get_viewport().get_texture().get_image().save_png(p)
			print("QA TOWN saved ", p)
	await _regular_views(w, cam, life, keeper)
	await _street_views(cam, life, keeper)
	await _react_views(cam, life, keeper)
	await _hold_views(cam, life, keeper)
	await _meet_views(cam, life, keeper)
	await _busker_views(cam, life, keeper)
	await _syrup_views(cam, keeper)
	await _home_views(cam, life, keeper)
	await _crowd_views(w, cam, life, keeper)
	NightClock.hold = -1.0


## Town life PR 3: regulars sitting, walking and at a counter, with close-ups of feet and seats; the square through the night.
func _regular_views(w: World, cam: Camera3D, life: TownLife, keeper: Node3D) -> void:
	for v in [["hazel", 17.0, "bench"], ["elias", 17.0, "dock"], ["otto", 16.5, "overlook"], ["mara", 16.6, "walk"],
			["pip", 15.9, "counter"], ["mara", 22.0, "diner"], ["bram", 20.0, "gas"]]:
		if OS.get_environment(ONLY_ENV) != "" and not (v[2] in OS.get_environment(ONLY_ENV).split(",")):
			continue
		NightClock.hold = v[1]
		var at := life.spot(v[0])
		keeper.global_position = at + Vector3(9, 0.3, 0)
		cam.look_at_from_position(at + Vector3(0, 60, 0.1), at + Vector3(0, 120, 0), Vector3.UP)   # away while they spawn
		var b: Guest = null
		for _k in 60:
			await get_tree().physics_frame
			b = life.bodies.get(v[0])
		if b == null:
			print("QA TOWN no body for ", v[0], " at ", v[1])
			continue
		var p0 := b.global_position
		var f := b.global_transform.basis.z.normalized()
		var sd := f.cross(Vector3.UP)
		for c in [["", p0 + (f + sd) * 1.6 + Vector3(0, 1.5, 0), p0 + Vector3(0, 0.9, 0)],   # from the front and a side: counters stand in front
				["feet", p0 + sd * 1.3 + f * 0.3 + Vector3(0, 0.4, 0), p0 + f * 0.25 + Vector3(0, 0.15, 0)],
				["back", p0 - f * 1.6 + sd * 0.8 + Vector3(0, 1.4, 0), p0 + Vector3(0, 0.6, 0)]]:
			cam.look_at_from_position(c[1], c[2], Vector3.UP)
			for _i in 12:
				await get_tree().process_frame
			var p := "%s/regular_%s_%s%s.png" % [dir, v[2], v[0], "_" + c[0] if c[0] != "" else ""]
			get_viewport().get_texture().get_image().save_png(p)
			print("QA TOWN saved ", p)
	if OS.get_environment(ONLY_ENV) == "" or "talk" in OS.get_environment(ONLY_ENV).split(","):
		await _talk_views(life, keeper, cam)
	for h in [15.0, 18.5, 22.0]:   # the square in the afternoon, at dusk and at night
		if OS.get_environment(ONLY_ENV) != "" and not ("square" in OS.get_environment(ONLY_ENV).split(",")):
			continue
		NightClock.hold = h
		var sq := life.to_world("square")
		keeper.global_position = sq + Vector3(0, 0.3, 14)
		cam.look_at_from_position(sq + Vector3(0, 60, 0.1), sq + Vector3(0, 120, 0), Vector3.UP)
		for _k in 60:
			await get_tree().physics_frame
		cam.look_at_from_position(sq + Vector3(4, 3.5, 16), sq + Vector3(-4, 0.8, -2), Vector3.UP)
		for _i in 40:
			await get_tree().process_frame
		var p := "%s/square_%d.png" % [dir, int(h * 10)]
		get_viewport().get_texture().get_image().save_png(p)
		print("QA TOWN saved ", p)


## Town people noticing the car (town_react.gd), at the first crossing: the horn (look, flinch, wave), waiting at the kerb,
## stepping aside, and walking in a storm.
func _react_views(cam: Camera3D, life: TownLife, keeper: Node3D) -> void:
	if OS.get_environment(ONLY_ENV) != "" and not ("react" in OS.get_environment(ONLY_ENV).split(",")):
		return
	var c := life.crowd
	var nav: TownNav = life._nav()
	var a := nav.to_global(nav.crossings[0][0])
	var b := nav.to_global(nav.crossings[0][1])
	var over := (b - a).normalized()
	var along := Vector3(-over.z, 0, over.x).normalized()
	NightClock.hold = 16.0
	c.enable(false)
	keeper.global_position = a - over * 16.0 + Vector3(0, 0.3, 0)
	CheckTownReact._car(life, a + along * 300.0, Vector3.ZERO)
	var three: Array[Guest] = []
	for i in 3:
		three.append(CheckTownReact._walker(life, life.to_global(life.on_walk(life.to_local(a + along * (i - 1.0) * 1.3))), "linger"))
		c._st[three[i]].spot.yaw = atan2(over.x, over.z) - life.global_rotation.y
	for _k in 60:
		await get_tree().physics_frame
	life.honked(a + along * 9.0)
	for i in 3:
		var s: Dictionary = c._st[three[i]].idle
		s.eye_d = 0.02
		s.word = ["", "Oh!", ""][i]
		s.flinch = TownIdle.FLINCH if i == 1 else 0.0
		s.wave = TownIdle.WAVE if i == 2 else 0.0
	for k in 60:
		await get_tree().physics_frame
		if k == 15 or k == 50:
			await _react_shot(cam, a + over * 3.6 + Vector3(0, 1.5, 0), a + Vector3(0, 0.9, 0), "react_horn_%d" % k)
	for w in three:
		c._free(w, "qa")
	var w := CheckTownReact._walker(life, a, "walk")
	w.path = [w.position, life.to_local(b)]
	w.walk = null
	CheckTownReact._car(life, (a + b) * 0.5 - along * 24.0, along * 8.0)
	for _k in 90:
		await get_tree().physics_frame
	await _react_shot(cam, a + along * 2.6 + over * 1.0 + Vector3(0, 1.4, 0), a + Vector3(0, 0.9, 0), "react_kerb")
	c._free(w, "qa")
	w = CheckTownReact._walker(life, (a + b) * 0.5, "linger")
	CheckTownReact._car(life, (a + b) * 0.5 - along * 18.0, along * 8.0)
	for _k in 30:
		await get_tree().physics_frame
	await _react_shot(cam, w.global_position + along * 2.8 + Vector3(0, 1.4, 0), w.global_position + Vector3(0, 0.8, 0), "react_dodge")
	c._free(w, "qa")
	life.react.car.free()
	life.react.car = null
	var was = GameState.n.get("event", "")
	GameState.n.event = "blizzard"
	w = CheckTownReact._walker(life, life.to_world("grocery_door_out"), "walk")
	c._walk(w, TownPlaces.PLACES["square"].pos)
	for _k in 150:
		await get_tree().physics_frame
	await _react_shot(cam, w.global_position + w.global_basis.x.normalized() * 2.4 + Vector3(0, 1.2, 0), w.global_position + Vector3(0, 0.9, 0), "react_storm")
	c._free(w, "qa")
	GameState.n.event = was
	c.enable(true)


## What people hold (town_hold.gd), each from both sides and from in front: at rest and mid sip, lift or look up
## (hold_<who>_<left|right|front>_<rest|beat>.png), the cup and the shopping bag on the move too.
func _hold_views(cam: Camera3D, life: TownLife, keeper: Node3D) -> void:
	if OS.get_environment(ONLY_ENV) != "" and not ("hold" in OS.get_environment(ONLY_ENV).split(",")):
		return
	var c := life.crowd
	c.enable(false)
	for v in [["elias", 17.0], ["hazel", 17.0], ["mara", 20.4], ["pip", 22.8], ["bram", 25.3], ["mara", 20.56], ["bag", 16.0], ["bagstand", 16.0]]:
		var b: Guest
		var s: Dictionary
		cam.look_at_from_position(keeper.global_position + Vector3(0, 60, 0.1), keeper.global_position + Vector3(0, 120, 0), Vector3.UP)   # away while they spawn
		if String(v[0]).begins_with("bag"):
			NightClock.hold = v[1]
			var at := life.to_world("grocery_door_out")
			keeper.global_position = at + Vector3(0, 0.3, 9)
			b = CheckTownReact._walker(life, at, "linger")
			s = c._st[b].idle
			TownHold.give(b, s, "bag")
			if v[0] == "bag":
				c._st[b].phase = "walk"
				c._walk(b, TownPlaces.PLACES["post_door_out"].pos)
			for _k in 150:
				await get_tree().physics_frame
		else:
			b = await CheckTownHold.body(life, keeper, v[0], v[1])
			if b == null:
				print("QA TOWN no body for ", v[0])
				continue
			s = life._st[v[0]].idle
		keeper.global_position += Vector3(0, 0, 4)
		var name: String = v[0] if v[1] != 20.56 else "marawalk"
		for when in ["rest", "beat"]:
			for side in [["left", 1.25, 0.35], ["right", -1.25, 0.35], ["front", 0.3, 1.4], ["top", 0.1, 0.75]]:
				s.eye_t = 0.0
				s.glance = -1.0
				s.cd = 9.0
				s.beat = 99.0
				s.beat_t = TownHold.BEAT.get(s.hold, 0.0) * 0.45 if when == "beat" else -1.0
				for _k in 25:
					if when == "beat":
						s.beat_t = TownHold.BEAT.get(s.hold, 0.0) * 0.45
					await get_tree().physics_frame
				var mid := b.global_position + Vector3(0, 1.0 + b.torso.position.y, 0)
				await _react_shot(cam, mid + b.global_basis.x.normalized() * side[1] + b.global_basis.z.normalized() * side[2] + Vector3(0, 0.9 if side[0] == "top" else 0.25, 0),
					mid + b.global_basis.z.normalized() * 0.15, "hold_%s_%s_%s" % [name, side[0], when])
			if v[0] == "hazel":   # the lap: the scarf and the yarn lying on it
				var lap := b.global_transform * Vector3(0, 0.78 + b.torso.position.y, 0.28)
				for i in 2:
					await _react_shot(cam, lap + b.global_basis.x * (0.62 if i else -0.62) + Vector3(0, 0.1, 0), lap, "hold_hazel_lap%d_%s" % [i, when])
			if v[0] == "elias":   # the line down to the float, from out over the water
				await _react_shot(cam, b.global_transform * Vector3(0.9, 0.3, 2.0), b.global_transform * Vector3(-0.17, -0.2, 0.9), "hold_elias_line_%s" % when)
			if v[0] == "elias" and when == "beat":   # turned to talk
				life.talking = "elias"
				keeper.global_position = b.global_transform * Vector3(0.9, 0.1, -1.0)
				for _k in 90:
					await get_tree().physics_frame
				await _react_shot(cam, b.global_transform * Vector3(0.5, 1.5, 1.7), b.global_transform * Vector3(0, 1.1, 0), "hold_elias_talk")
				await _react_shot(cam, b.global_transform * Vector3(-1.5, 1.4, 0.6), b.global_transform * Vector3(0, 1.1, 0), "hold_elias_talkside")
				life.talking = ""
			if s.hold == "bag":
				break
		if String(v[0]).begins_with("bag"):
			c._free(b, "qa")
	c.enable(true)


## Regulars stopping to talk (town_meet.gd): Mara and Pip on Main Street with the clock running, Elias and Hazel on their
## benches, each line from the front and both sides (meet_<where>_<n>_<side>.png).
func _meet_views(cam: Camera3D, life: TownLife, keeper: Node3D) -> void:
	if OS.get_environment(ONLY_ENV) != "" and not ("meet" in OS.get_environment(ONLY_ENV).split(",")):
		return
	life.crowd.enable(false)
	for v in [["street", 16.3, life.to_global(Vector3(-1.2, 0.2, -10.6)), "mara", "pip"],
			["bench", 22.0, life.to_world("bench_square_1"), "elias", "hazel"]]:
		cam.look_at_from_position(v[2] + Vector3(0, 60, 0.1), v[2] + Vector3(0, 120, 0), Vector3.UP)   # away while they spawn
		keeper.global_position = v[2] + Vector3(14, 0.3, 0)
		for k in life.bodies.keys():
			life._free(k, "qa")
		var hour: float = v[1]
		NightClock.hold = hour
		for _k in 60:
			await get_tree().physics_frame
		life.meets.reset()
		while life.meets.with(v[3]) != v[4] and hour < v[1] + 1.0:
			if v[0] == "street":
				hour += 1.0 / Engine.physics_ticks_per_second / TownLife.SECS_PER_HOUR
				NightClock.hold = hour
			await get_tree().physics_frame
		if life.meets.with(v[3]) != v[4]:
			print("QA TOWN no chat ", v[0])
			continue
		var a: Guest = life.bodies[v[3]]
		var b: Guest = life.bodies[v[4]]
		for n in 2:
			for _k in Engine.physics_ticks_per_second * (2 if n == 0 else 4):
				await get_tree().physics_frame
			var mid := (a.global_position + b.global_position) / 2.0 + Vector3(0, 0.9, 0)
			var along := (b.global_position - a.global_position) * Vector3(1, 0, 1)
			var far := along.length()
			var side := along.normalized().cross(Vector3.UP)
			if side.dot(a.global_basis.z + b.global_basis.z) < 0.0:
				side = -side
			var from := mid + side * (far * 0.75 + 1.6) + Vector3(0, 0.6, 0)
			if v[0] == "bench":   # the bandstand stands between the benches' fronts: from behind them, over their heads
				from = mid - side * (far * 0.45 + 1.0) + along.normalized() * 1.6 + Vector3(0, 3.2, 0)
			cam.look_at_from_position(from, mid, Vector3.UP)   # settle first: a long jump shows half way for a few frames
			for _k in 12:
				await get_tree().process_frame
			await _react_shot(cam, from, mid, "meet_%s_%d_front" % [v[0], n])
			for g in [["a", a], ["b", b]]:
				var p: Vector3 = g[1].global_position
				var f: Vector3 = g[1].global_basis.z.normalized()
				await _react_shot(cam, p + (f + f.cross(Vector3.UP)) * 1.2 + Vector3(0, 1.3, 0), p + Vector3(0, 0.8, 0), "meet_%s_%d_%s" % [v[0], n, g[0]])
				await _react_shot(cam, p + f.cross(Vector3.UP) * -1.5 + Vector3(0, 0.9, 0), p + Vector3(0, 0.7, 0), "meet_%s_%d_%sside" % [v[0], n, g[0]])
	life.meets.reset()
	life.crowd.enable(true)


## Birch Hill Syrup (syrup_mill.gd) from the road, round the yard and in the room, by day and by night (syrup_<view>_<when>.png).
func _syrup_views(cam: Camera3D, keeper: Node3D) -> void:
	if OS.get_environment(ONLY_ENV) != "" and not ("syrup" in OS.get_environment(ONLY_ENV).split(",")):
		return
	var m: SyrupMill = (get_tree().get_first_node_in_group("syrup_mill") as SyrupMill)
	keeper.global_position = m.to_global(Vector3(0.5, 0.4, -1.2))
	var g := func(p: Vector3) -> Vector3: return m.to_global(p)
	for when in ["day", "eve"]:
		NightClock.hold = 15.0 if when == "day" else 22.5
		for _k in 240:
			await get_tree().physics_frame
		for v in [["road", Vector3(-14, 1.7, 19), Vector3(0, 2.4, 0)], ["front", Vector3(1.5, 1.7, 11), Vector3(0, 2.6, 0)], ["left", Vector3(-12, 2.2, 6), Vector3(-3, 1.6, -2)], ["right", Vector3(11.5, 2.2, 4), Vector3(4, 1.4, -3)],
				["back", Vector3(9, 4, -14), Vector3(0, 2.4, -3)], ["door", Vector3(1.6, 1.6, 3.6), Vector3(0, 1.4, 0)], ["tree", Vector3(-7.4, 1.5, 6.6), Vector3(-9.6, 1.1, 5.6)], ["sled", Vector3(8.6, 1.6, 6.2), Vector3(6.4, 0.7, 3.4)],
				["shed", Vector3(9.4, 1.7, -0.2), Vector3(5.4, 0.8, -4)], ["high", Vector3(-16, 13, 18), Vector3(0, 1, 0)],
				["in", Vector3(0.6, 1.8, -0.5), Vector3(-0.9, 1.1, -5.2)], ["counter", Vector3(-0.3, 1.8, -1.2), Vector3(3.2, 1.1, -4.6)], ["pan", Vector3(-0.2, 1.9, -2.2), Vector3(-1.7, 0.9, -4.4)], ["bench", Vector3(0.6, 1.75, -4.4), Vector3(1.6, 1.2, -7.2)],
				["out", Vector3(0.7, 1.8, -5.6), Vector3(-0.4, 1.2, 0)], ["odile", Vector3(1.0, 1.6, -3.4), Vector3(-0.52, 1.0, -3.95)], ["percy", Vector3(1.4, 1.6, -3.5), Vector3(3.02, 1.1, -3.62)], ["behind", Vector3(3.3, 1.7, -2.0), Vector3(2.9, 0.7, -3.8)]]:
			await _react_shot(cam, g.call(v[1]), g.call(v[2]), "syrup_%s_%s" % [v[0], when])
	NightClock.hold = -1.0


## Amos in the bandstand (town_busker.gd): playing, from all round, close on each hand, resting, walking over, and at night (busker_<view>.png).
func _busker_views(cam: Camera3D, life: TownLife, keeper: Node3D) -> void:
	if OS.get_environment(ONLY_ENV) != "" and not ("busker" in OS.get_environment(ONLY_ENV).split(",")):
		return
	GameState.g.night = 1
	var b := await CheckTownHold.body(life, keeper, "amos", 16.0, 4.0)
	var k := life.busker
	if b == null:
		print("QA TOWN no body for amos")
		return
	k.start(0)
	k.t = 0.0
	keeper.global_position += Vector3(0, 0, 3)
	var g := func(p: Vector3) -> Vector3: return b.global_transform * p
	for v in [["front", Vector3(0.1, 1.15, 2.0), Vector3(0, 0.75, 0)], ["left", Vector3(1.7, 1.2, 0.9), Vector3(0, 0.75, 0.1)], ["right", Vector3(-1.7, 1.2, 0.7), Vector3(0, 0.75, 0.1)],
			["back", Vector3(0.6, 1.3, -1.9), Vector3(0, 0.7, 0)], ["seat", Vector3(1.1, 0.35, 1.0), Vector3(0, 0.4, 0)], ["fret", Vector3(0.5, 1.15, 1.0), Vector3(0.28, 0.72, 0.25)],
			["pick", Vector3(-0.35, 1.1, 1.0), Vector3(-0.06, 0.62, 0.25)], ["top", Vector3(0, 1.75, 0.75), Vector3(0, 0.65, 0.2)], ["wide", Vector3(-3.2, 1.3, 5.6), Vector3(0, 0.6, 0)]]:
		for n in (3 if v[0] in ["front", "fret", "pick"] else 1):
			for _k in 23:
				await get_tree().physics_frame
			await _react_shot(cam, g.call(v[1]), g.call(v[2]), "busker_%s%d" % [v[0], n])
	k._stop()
	k._rest = 60.0
	for _k in 60:
		await get_tree().physics_frame
	await _react_shot(cam, g.call(Vector3(0.4, 1.15, 1.9)), g.call(Vector3(0, 0.75, 0)), "busker_rest")
	NightClock.hold = 20.0
	k.start(1)
	for _k in 200:
		await get_tree().physics_frame
	await _react_shot(cam, g.call(Vector3(-1.6, 1.2, 3.6)), g.call(Vector3(0, 0.8, 0)), "busker_evening")
	NightClock.hold = 20.76
	for _k in 170:
		await get_tree().physics_frame
	if is_instance_valid(b):
		for v in [["walkback", Vector3(0.7, 1.4, -1.9)], ["walkside", Vector3(1.8, 1.2, 0.2)], ["walkfront", Vector3(0.4, 1.3, 2.0)]]:
			await _react_shot(cam, g.call(v[1]), g.call(Vector3(0, 0.8, 0)), "busker_" + v[0])


## Town homes (town_home.gd): every house from the street and through both windows, by day, by evening and after bedtime,
## its door from the side, and the room from inside for clipping (home_<house>_<view>_<when>.png). QA_TOWN_ONLY=home for
## only these; QA_HOUSE=house03,house09 for some.
func _home_views(cam: Camera3D, life: TownLife, keeper: Node3D) -> void:
	if OS.get_environment(ONLY_ENV) != "" and not ("home" in OS.get_environment(ONLY_ENV).split(",")):
		return
	life.crowd.enable(false)
	var some := OS.get_environment("QA_HOUSE")
	for house in TownHomes.HOUSES:
		if some != "" and not house in some.split(","):
			continue
		var room: Dictionary = life.homes.rooms[house]
		var at := func(p: Vector3) -> Vector3: return life.to_global(room.xf * TownHomes.fit(p, room.w, room.layout.get("rigid", false)))
		var who: Array = TownHomes.PEOPLE.keys().filter(func(k): return life._folk[k].home == "home_" + house)
		var best := {}   # "day" and "eve": the hour the most of them are in and up
		var score := {"day": 0, "eve": 0}
		var bed := 0.0
		for k in who:
			bed = maxf(bed, TownHomes.bedtime(life._folk[k]))
		for n in range(20, 116):
			var h := n / 4.0
			var c := 0
			for k in who:
				var f: Dictionary = life._folk[k]
				var w := TownFolk.where(f, h + 0.05, life.walk_hours)
				if not w.walking and w.place == f.home and TownFolk.activity(f, h) != "bed":
					c += 1
			var when := "day" if h < 17.0 else "eve"
			if c > score[when]:
				score[when] = c
				best[when] = h + 0.05
		keeper.global_position = at.call(Vector3(0, 0.4, 16))
		for when in ["day", "eve", "bed"]:
			if when != "bed" and not best.has(when):
				continue
			cam.look_at_from_position(at.call(Vector3(0, 60, 20)), at.call(Vector3(0, 120, 20)), Vector3.UP)   # away while they come and go
			NightClock.hold = bed + 0.3 if when == "bed" else best[when]
			for k in life.homes.inside.keys():
				life.homes.inside[k].body.queue_free()
				life.homes.inside.erase(k)
			for _k in 240:
				await get_tree().physics_frame
			var views := [["front", Vector3(0, 2.6, 9.0), Vector3(0, 1.8, 0)],
				["left", Vector3(-1.9, 1.75, 2.0), Vector3(-2.4, 1.15, -2.0)],
				["right", Vector3(1.9, 1.75, 2.0), Vector3(2.4, 1.15, -2.0)]]
			if when != "bed":
				views += [["in", Vector3(0, 2.2, -0.3), Vector3(0, 0.9, -3.0)],
					["inleft", Vector3(-0.3, 1.7, -0.5), Vector3(-2.4, 0.8, -2.0)],
					["inright", Vector3(0.3, 1.7, -0.5), Vector3(2.4, 0.8, -2.0)],
					["door", Vector3(3.3, 1.8, 4.5), Vector3(0, 1.2, 0)]]
			for v in views:
				cam.look_at_from_position(at.call(v[1]), at.call(v[2]), Vector3.UP)
				for _k in 12:
					await get_tree().process_frame
				await _react_shot(cam, at.call(v[1]), at.call(v[2]), "home_%s_%s_%s" % [house, v[0], when])
		print("QA TOWN home %s day %s eve %s bed %.2f" % [house, best.get("day"), best.get("eve"), bed])
	life.crowd.enable(true)


func _react_shot(cam: Camera3D, from: Vector3, to: Vector3, file: String) -> void:
	cam.look_at_from_position(from, to, Vector3.UP)
	for _i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, file])
	print("QA TOWN saved ", file)


## The crowd on the move (2026-12-13, sidewalks and steering): at 4 PM with the keeper on Main Street, a high look down
## on the street by the grocery, the post office and the square, every 12 s for a minute (street_<where>_<n>.png):
## people on the sidewalks, crossing at crossings, apart from each other.
func _street_views(cam: Camera3D, life: TownLife, keeper: Node3D) -> void:
	if OS.get_environment(ONLY_ENV) != "" and not ("street" in OS.get_environment(ONLY_ENV).split(",")):
		return
	NightClock.hold = 16.0
	for where in ["grocery_door_out", "post_door_out", "square"]:
		var at := life.to_world(where)
		keeper.global_position = at + Vector3(0, 0.3, 30)
		cam.look_at_from_position(at + Vector3(0, 60, 0.1), at + Vector3(0, 120, 0), Vector3.UP)
		for _k in Engine.physics_ticks_per_second * 30:
			await get_tree().physics_frame
		for n in 5:
			cam.look_at_from_position(at + Vector3(5, 7, 9), at + Vector3(0, 0.5, 1), Vector3.UP)
			for _k in Engine.physics_ticks_per_second * 12:
				await get_tree().physics_frame
			var p := "%s/street_%s_%d.png" % [dir, where.get_slice("_", 0), n]
			get_viewport().get_texture().get_image().save_png(p)
			print("QA TOWN saved ", p)


## Town life PR 5: the square's crowd at 4 PM, 9 PM and 1 AM, walkers and the dog walker close up, then a body stood on
## every errand spot (feet against planters, steps and walls).
func _crowd_views(w: World, cam: Camera3D, life: TownLife, keeper: Node3D) -> void:
	if OS.get_environment(ONLY_ENV) != "" and not ("crowd" in OS.get_environment(ONLY_ENV).split(",")):
		return
	var sq := life.to_world("square")
	for h in [16.0, 21.0, 25.0]:
		NightClock.hold = h
		keeper.global_position = sq + Vector3(0, 0.3, 14)
		cam.look_at_from_position(sq + Vector3(0, 60, 0.1), sq + Vector3(0, 120, 0), Vector3.UP)   # away while they spawn
		for _k in Engine.physics_ticks_per_second * 45:
			await get_tree().physics_frame
		cam.look_at_from_position(sq + Vector3(4, 3.5, 16), sq + Vector3(-4, 0.8, -2), Vector3.UP)
		for _i in 40:
			await get_tree().process_frame
		var p := "%s/crowd_square_%d.png" % [dir, int(h)]
		get_viewport().get_texture().get_image().save_png(p)
		print("QA TOWN saved ", p)
		var shown := 0
		for g in life.crowd.live.duplicate():
			if shown >= 2 or not is_instance_valid(g):
				break
			shown += 1
			await _body_shot(cam, g, "crowd_walker_%d_%d" % [int(h), shown])
		for g in life.crowd.live.duplicate():   # the dog walker: side on to the dog, then from behind
			if is_instance_valid(g) and life.crowd.errand(g).has("dog"):
				var d: Node3D = life.crowd._st[g].dog.node
				print("QA TOWN dog ", d.global_position, " walker ", g.global_position, " visible ", d.is_visible_in_tree())
				await _body_shot(cam, d, "crowd_dog_%d" % int(h))
				var mid: Vector3 = (d.global_position + g.global_position) / 2.0
				cam.look_at_from_position(mid + g.global_transform.basis.x.normalized() * 2.6 + Vector3(0, 1.4, 0), mid + Vector3(0, 0.5, 0), Vector3.UP)
				for _i in 4:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png("%s/crowd_leash_%d.png" % [dir, int(h)])
	NightClock.hold = 16.0
	life.crowd.enable(false)
	for s in life.crowd.spots(16.0):
		if s.pose == "sit":
			continue
		var g := Guest.new()
		g.data = {"look": TownFolk.OUTFITS[0], "key": "qa", "name": ""}
		life.add_child(g)
		g.build()
		g.stand_still()
		g.position = s.pos
		g.rotation.y = s.yaw
		keeper.global_position = g.global_position + Vector3(12, 0.3, 0)
		await get_tree().physics_frame
		g.position.y = life._ground(g)
		await _body_shot(cam, g, "spot_" + String(s.name))
		g.queue_free()
	life.crowd.enable(true)


## `g` from the first of eight sides with a clear line to their shins.
func _body_shot(cam: Camera3D, g: Node3D, file: String) -> void:
	var p0 := g.global_position
	var f := g.global_transform.basis.z.normalized()
	var eye := p0 + f * 2.2 + Vector3(0, 1.3, 0)
	for k in 8:
		var e := p0 + f.rotated(Vector3.UP, 0.6 + TAU * k / 8.0) * 2.2 + Vector3(0, 1.3, 0)
		if cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(e, p0 + Vector3(0, 0.5, 0))).is_empty():
			eye = e
			break
	cam.look_at_from_position(eye, p0 + Vector3(0, 0.6, 0), Vector3.UP)
	for _i in 4:
		await get_tree().process_frame
	var p := "%s/%s.png" % [dir, file]
	get_viewport().get_texture().get_image().save_png(p)
	print("QA TOWN saved ", p)


## Town life PR 4: talking, as the keeper sees it: Hazel on her bench (stranger) and Mara by the river (known).
func _talk_views(life: TownLife, keeper: Node3D, cam: Camera3D) -> void:
	var mgr := get_tree().get_first_node_in_group("guests_mgr") as Guests
	var met: Dictionary = GameState.g.townMet.duplicate()
	var met_day: Dictionary = GameState.g.townMetDay.duplicate()
	for v in [["hazel", 17.0, 0], ["mara", 16.6, 3]]:
		NightClock.hold = v[1]
		var at := life.spot(v[0])
		keeper.global_position = at + Vector3(9, 0.3, 0)
		cam.current = true
		cam.look_at_from_position(at + Vector3(0, 60, 0.1), at + Vector3(0, 120, 0), Vector3.UP)
		for _k in 60:
			await get_tree().physics_frame
		var b: Guest = life.bodies.get(v[0])
		if b == null:
			print("QA TOWN no body to talk to: ", v[0])
			continue
		var d := b.global_basis.z.normalized().rotated(Vector3.UP, 0.6)
		keeper.global_position = b.global_position + d * 1.4 + Vector3(0, 0.1, 0)
		keeper.rotation.y = atan2(d.x, d.z)
		GameState.g.townMet = {v[0]: v[2]}
		GameState.g.townMetDay = {}
		keeper.cam.make_current()
		life.talk(v[0])
		var up: Node = mgr.convo
		while up and not up is CanvasLayer:
			up = up.get_parent()
		(up if up else mgr.convo).visible = true
		for _k in 90:
			await get_tree().physics_frame
		mgr.convo.advance()   # the whole line, not mid-typing
		for _k in 4:
			await get_tree().process_frame
		var p := "%s/talk_%s.png" % [dir, v[0]]
		get_viewport().get_texture().get_image().save_png(p)
		print("QA TOWN saved ", p)
		mgr.convo.end()
	GameState.g.townMet = met
	GameState.g.townMetDay = met_day
	cam.current = true


## `-- --inn --qa-town x --perf-town`: the keeper on Main Street at 5 PM looking down it, then mean frame ms and draw calls
## with town life on, the crowd off, all town life off (its bodies freed), to see what the townsfolk cost, and then the
## stores' props hidden and shown, twice.
func _perf_town(w: World) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(OS.get_environment("QA_FPS"))   # QA_FPS=120: does it hold a steady 120?
	var life := w.town.get_node("Life") as TownLife
	var keeper := get_tree().get_first_node_in_group("player") as CharacterBody3D
	NightClock.hold = 17.0
	keeper.global_position = w.town.to_global(Vector3(26, 1.0, 3))
	keeper.rotation.y = atan2(-1.0, 0.0)   # looking east along Main Street, toward the square
	var at := OS.get_environment("QA_PERF_AT").split_floats(",")   # town x, z, keeper yaw, sky hour: another viewpoint
	if at.size() == 4:
		keeper.global_position = w.town.to_global(Vector3(at[0], 1.0, at[1]))
		keeper.rotation.y = w.town.global_rotation.y + at[2]
		NightClock.hold = at[3]
	if OS.has_environment("QA_PITCH"):   # looking up or down, radians
		get_viewport().get_camera_3d().rotation.x = float(OS.get_environment("QA_PITCH"))
	await get_tree().create_timer(12.0).timeout
	for b in get_tree().get_nodes_in_group("townfolk"):
		var at_b: Vector3 = b.global_position
		var bits := []
		for f in [func(): life.on_walk(life.to_local(at_b)), func(): NavigationServer3D.map_get_closest_point(life.get_world_3d().navigation_map, at_b), func(): life._ground(b)]:
			var t0 := Time.get_ticks_usec()
			for _k in 20:
				f.call()
			bits.append((Time.get_ticks_usec() - t0) / 20.0)
		print("PERF body %s: us a call: walk point %.0f, map point %.0f, ground ray %.0f" % [b.name, bits[0], bits[1], bits[2]])
	var nav := w.town.get_node("Nav") as TownNav
	var worst_nav := 0.0
	for _k in 2000:
		var pt: Vector3 = nav.to_global(nav.navigation_mesh.get_vertices()[randi() % nav.navigation_mesh.get_vertices().size()]) + Vector3(randf_range(-1, 1), randf_range(-0.2, 0.2), randf_range(-1, 1))
		worst_nav = maxf(worst_nav, absf(nav.walk_point(pt).distance_to(pt) - NavigationServer3D.region_get_closest_point(nav.get_rid(), pt).distance_to(pt)))
	print("PERF grid vs server, worst difference %.4f m" % worst_nav)
	for q in [life.crowd, life]:
		var t0 := Time.get_ticks_usec()
		for _k in 20:
			q._physics_process(1.0 / 60.0)
		print("PERF %s physics tick: %.2f ms" % [q.name, (Time.get_ticks_usec() - t0) / 20000.0])
	print("PERF nav polygons ", (w.town.get_node("Nav") as TownNav).navigation_mesh.get_polygon_count())
	if "--qa-presets" in OS.get_cmdline_user_args():
		await load("res://tools/perf_walk.gd").presets(get_tree(), "town 5 PM")
		return
	if "--perf-ablate" in OS.get_cmdline_user_args():
		await load("res://tools/perf_walk.gd").ablate(get_tree())
		return
	if "--perf-ab" in OS.get_cmdline_user_args():   # things on and off by turns in one run: runs differ by more than most save
		await _perf_ab(w)
		return
	if "--perf-owners" in OS.get_cmdline_user_args():   # draw calls each part of the scene costs here, and how far merging would take it
		var parts: Array = w.town.get_children() + w.get_children() + get_tree().current_scene.get_children()
		if OS.has_environment("QA_OWNERS"):   # paths under World: just their children
			parts = []
		for top: String in OS.get_environment("QA_OWNERS").split(",", false):
			parts += w.get_node(top).get_children() if w.has_node(top) else []
		var tris := func() -> Array:   # thousands drawn: in the picture, in the shadow maps
			return [Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_TYPE_SHADOW].map(func(t): return get_viewport().get_render_info(t, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000)
		var base := await _draws()
		var all: Array = tris.call()
		print("PERF owners %d k triangles in the picture, %d k in shadows" % all)
		print("PERF owners base %d draws" % base)
		var rows := []
		for n in parts:
			if not is_instance_valid(n) or not n is Node3D or not n.visible or n == w.town:
				continue
			var tot := 0
			var pm := {}
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				if mi.mesh and mi.is_visible_in_tree():
					for i in mi.mesh.get_surface_count():
						tot += 1
						pm[mi.get_active_material(i)] = 1
			n.visible = false
			var c := await _draws()
			var left: Array = tris.call()
			n.visible = true
			rows.append([all[0] - left[0], all[1] - left[1], base - c, tot, pm.size(), n.get_path(), n.get_script().resource_path.get_file() if n.get_script() else ""])
		rows.sort_custom(func(a, b): return a[0] + a[1] > b[0] + b[1])
		for r in rows.slice(0, 40):
			print("PERF owner %5d k, shadows %5d k, %5d draws, %4d surfaces, %3d materials  %s %s" % r)
		return
	if "--perf-scripts" in OS.get_cmdline_user_args():
		await _perf_scripts()
		return
	for step in ["life on", "crowd phys off", "crowd proc off", "life phys off", "life proc off", "hidden", "life off", "props off", "props on", "props off", "props on"]:
		match step:
			"crowd phys off": life.crowd.set_physics_process(false)
			"crowd proc off": life.crowd.set_process(false)
			"life phys off": life.set_physics_process(false)
			"life proc off": life.set_process(false)
			"hidden":
				for n in get_tree().get_nodes_in_group("townfolk"):
					n.visible = false
			"life off":
				life.crowd.enable(false)
				for k in life.bodies.keys():
					life._free(k, "perf")
			"props off", "props on":   # the stores' clay props (check_shop_props.gd)
				for s in CheckShopProps.STORES:
					w.town.get_node(s + "/Props").visible = step == "props on"
		await get_tree().create_timer(2.0).timeout
		var bodies := get_tree().get_nodes_in_group("townfolk").size()
		var ms: String = await _frames(600)
		var vp := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vp, true)
		var cg := Vector4.ZERO   # render CPU, GPU, physics ticks and scripts, ms
		for _k in 120:
			await get_tree().process_frame
			cg += Vector4(RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(), RenderingServer.viewport_get_measured_render_time_gpu(vp),
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0) / 120.0
		print("PERF town      render cpu %.2f gpu %.2f, worst physics tick %.2f, worst process %.2f, primitives %d, objects %d" % [cg.x, cg.y, cg.z, cg.w,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))])
		print("PERF town %-10s %s  draw calls %5d  townfolk %d  nodes %d" % [step, ms,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), bodies, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])


## `--perf-town --perf-scripts`: every script with a _process or _physics_process called by hand, summed over its nodes: ms a call, biggest first.
func _perf_scripts() -> void:
	var cost := {}
	for n in get_tree().root.find_children("*", "", true, false):
		if n == self or n.get_script() == null:
			continue
		for f in ["_process", "_physics_process"]:
			if n.has_method(f) and n.can_process() and (n.is_processing() if f == "_process" else n.is_physics_processing()):
				var t0 := Time.get_ticks_usec()
				for _k in 10:
					n.call(f, 0.004)
				var e: Array = cost.get_or_add("%s %s" % [n.get_script().resource_path.get_file(), f], [0.0, 0])
				e[0] += (Time.get_ticks_usec() - t0) / 10000.0
				e[1] += 1
	var rows := cost.keys()
	rows.sort_custom(func(a, b): return cost[a][0] > cost[b][0])
	for r in rows.slice(0, 30):
		print("PERF script %6.2f ms  x%-4d %s" % [cost[r][0], cost[r][1], r])


func _perf_ab(w: World) -> void:
	var tr := get_tree()
	var life: Node = w.town.get_node("Life")
	var steps := {"interpolation": func(on): tr.physics_interpolation = on,
		"physics 60 to 1 Hz": func(on): Engine.physics_ticks_per_second = 60 if on else 1,
		"townsfolk": func(on):
			life.visible = on
			life.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED}
	steps["nothing"] = func(_on): pass
	var traffic := w.town.get_node("Traffic") as TownTraffic   # three of the town's cars held in view up the street
	traffic.manual = true
	for c in traffic.live():
		traffic._put_away(c)
	for q in [Vector2(46, -3), Vector2(39, 1), Vector2(32, 1.5)]:
		_put_car(traffic, "square", q)
	var t0 := Time.get_ticks_usec()
	for _k in 60:
		traffic.step(0.0001)
	print("PERF Traffic step, three cars out: %.2f ms" % ((Time.get_ticks_usec() - t0) / 60000.0))
	steps["Traffic"] = func(on): traffic.visible = on
	var with := await _draws()
	traffic.visible = false
	print("PERF Traffic draw calls: %d with, %d without" % [with, await _draws()])
	traffic.visible = true
	if dir != "x":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join("traffic_perf.png"))
	for k in ["Smoke", "Birds", "Gusts"]:   # town.gd's air
		steps[k] = func(on):
			w.town.get_node(k).visible = on
			w.town.get_node(k).process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
	steps["Chores"] = func(on): life.get_node("Chores").visible = on   # the morning's snow: QA_PERF_AT=0,0,1.57,8
	steps["physics server"] = func(on): PhysicsServer3D.set_active(on)
	steps["navigation server"] = func(on): NavigationServer3D.set_active(on)
	steps["townsfolk drawn"] = func(on): life.visible = on
	steps["particles"] = func(on):
		for n in get_tree().root.find_children("*", "GPUParticles3D", true, false):
			n.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
	var anims := {}   # who owns the animations that play -> them
	for n: AnimationMixer in get_tree().root.find_children("*", "AnimationMixer", true, false):
		if n.active and n.can_process() and (not n is AnimationPlayer or n.is_playing()):
			var top: Node = n
			while top.get_parent() != tr.current_scene and top.get_parent() != w.town and top.get_parent() != w:
				top = top.get_parent()
			anims.get_or_add(top.name, []).append(n)
	for k in anims:
		steps["%d animations of %s" % [anims[k].size(), k]] = func(on): anims[k].map(func(n): n.active = on)
	print("PERF ab active bodies %d, pairs %d, islands %d" % [Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
		Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT)])
	for b: StaticBatch in w.get_children().filter(func(n): return n is StaticBatch):
		steps["merge"] = func(on):
			b.set_process(on)
			for pc in b.pieces.values():
				for m in pc.merged:
					m.visible = on
				for q in pc.parts:
					RenderingServer.instance_set_visible(q[0].get_instance(), not on and q[0].is_visible_in_tree())
	for n in tr.current_scene.get_children() + w.get_children() + tr.current_scene.get_node("Inn").get_children():
		if n != w and n != self and n != w.town and n != life and n.get_script():
			steps["scripts of %s %s" % [n.name, n.get_script().resource_path.get_file()]] = func(on): n.process_mode = PROCESS_MODE_INHERIT if on else PROCESS_MODE_DISABLED
	for k in steps:
		if OS.get_environment(ONLY_ENV) != "" and not k in OS.get_environment(ONLY_ENV).split(","):
			continue
		var ms := {true: [], false: []}
		for i in (16 if not k.begins_with("scripts") else 8):
			var on := i % 2 == 0
			steps[k].call(on)
			await tr.create_timer(0.3).timeout
			for _i in 150:
				var last := Time.get_ticks_usec()
				await tr.process_frame
				ms[on].append((Time.get_ticks_usec() - last) / 1000.0)
		steps[k].call(true)
		for on in ms:
			ms[on].sort()
		var mid: int = ms[true].size() / 2
		print("PERF ab %-50s saves %5.2f ms: %5.2f with, %5.2f without" % [k, ms[true][mid] - ms[false][mid], ms[true][mid], ms[false][mid]])


func _draws() -> int:
	for _i in 4:
		await get_tree().process_frame
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))


func _frames(n: int) -> String:
	var ts := []
	var last := Time.get_ticks_usec()
	for i in n:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		ts.append((now - last) / 1000.0)
		last = now
	return load("res://tools/perf_walk.gd").spread(ts)


## Chimney smoke by day, at supper and at night, the pigeons feeding and going up, the crows on their ridge and at the bell, a gust.
func _sign_views(cam: Camera3D) -> void:   # blender/clay_signs.py: NoColSign in each shop's model
	var signs := get_tree().root.find_children("NoColSign", "MeshInstance3D", true, false)
	print("QA SIGNS ", signs.size())
	for hs in (OS.get_environment("QA_HOURS") if OS.get_environment("QA_HOURS") != "" else "13,21").split(","):
		NightClock.hold = float(hs)
		for s: MeshInstance3D in signs:
			var shop: String = s.owner.scene_file_path.get_file().get_basename() if s.owner else str(s.get_path())
			if OS.get_environment(ONLY_ENV) != "" and not (shop in OS.get_environment(ONLY_ENV).split(",")):
				continue
			var at := s.global_transform * s.get_aabb().get_center()
			var out := s.global_basis.z.normalized()
			var side := s.global_basis.x.normalized()
			var size := maxf(s.get_aabb().size.x, s.get_aabb().size.y * 1.6)
			for far in [true, false]:
				var eye := at + out * (size + 7.0 if far else size * 0.85 + 0.4) + side * (-3.0 if far else size * 0.25)
				eye.y = s.global_position.y + 1.7 if far else at.y - 0.4
				cam.look_at_from_position(eye, at - (Vector3.UP * 1.2 if far else Vector3.ZERO), Vector3.UP)
				for i in 45:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png("%s/sign_%s_%s_%d.png" % [dir, shop, "far" if far else "near", int(float(hs))])
			print("QA SIGN ", shop, " ", s.global_position)


## `--qa-browse`: every shop's Open sign with the door shut and open, then people at the shelves and at a window, a picture
## every 0.15 s as they go from one routine to the next.
func _browse_views(w: World, cam: Camera3D) -> void:
	var life := w.town.get_node("Life") as TownLife
	var keeper := get_tree().get_first_node_in_group("player") as Node3D
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # it jumps from view to view
	var snap := func(file: String) -> void:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, file])
	NightClock.hold = 16.0
	life.crowd.enable(false)
	for shop in w.town.get_children().filter(func(n): return n.get("sign") is Node3D):
		if OS.get_environment(ONLY_ENV) != "" and not (shop.kind in OS.get_environment(ONLY_ENV).split(",")):
			continue
		var out := (life.to_world(shop.kind + "_door_out") - life.to_world(shop.kind + "_door_in")).normalized()
		var side := out.cross(Vector3.UP)
		keeper.global_position = life.to_world(shop.kind + "_door_out") + out * 5.0 + Vector3(0, 0.3, 0)
		for open in [false, true]:
			shop.door.keeper_open = open
			for _k in 90:
				await get_tree().physics_frame
			var at: Vector3 = shop.sign.global_position - Vector3(0, 0.12, 0)
			var face: Vector3 = (shop.sign.get_parent() as Node3D).global_basis.z.normalized()
			var along := face.cross(Vector3.UP)
			cam.look_at_from_position(at + face * 0.35 + along * 0.75 + Vector3(0, 0.1, 0), at, Vector3.UP)   # nearly along the door: a gap shows
			await snap.call("open_%s_%s_side" % [shop.kind, "open" if open else "shut"])
			if not open:
				cam.look_at_from_position(at + out * 1.5 + side * 0.5, at, Vector3.UP)
				await snap.call("open_%s_front" % shop.kind)
		shop.door.keeper_open = false
	for v in [["grocery_door_in", 0], ["records_door_in", 1], ["clothing_door_out", 4], ["square", 11]]:
		var P := life.crowd.browse(v[0]) if v[0] != "square" else TownPlaces.PLACES.square
		if P.is_empty():
			continue
		var g := life.crowd._body(v[1])
		g.position = P.pos
		g.rotation.y = P.get("yaw", TownPlaces.PLACES[v[0]].yaw)
		life.crowd.live.append(g)
		life.crowd._st[g] = {"phase": "linger", "spot": {"name": v[0], "shop": "", "pose": "stand", "yaw": g.rotation.y, "pos": g.position}, "t": 999.0, "wave": 0.0,
			"sit_k": -1.0, "speed": 0.9, "idle": TownIdle.fresh()}
		keeper.global_position = life.to_world(String(v[0]).replace("_in", "_out")) + Vector3(0, 0.3, 0)
		var s: Dictionary = life.crowd._st[g].idle
		s.cd = 999.0
		var back := -g.global_basis.z.normalized()
		cam.look_at_from_position(g.global_position + back * 1.3 + g.global_basis.x.normalized() * 1.1 + Vector3(0, 1.35, 0), g.global_position + Vector3(0, 0.95, 0), Vector3.UP)
		for d in ["look", "", "", "", "", ""] if v[0] != "square" else ["look", "hug", "cold", "hug", "look", "point"]:   # what they pick for themselves; out in the cold, the lot
			if d != "":
				s.do = d
			s.left = 0.0 if d == "" else 2.0
			for i in 10:
				for _k in 9:
					await get_tree().physics_frame
				await snap.call("browse_%s_%s_%02d" % [v[0], s.do, Engine.get_physics_frames() % 100000])
		life.crowd._free(g, "pictured")
	life.crowd.enable(true)


func _air_views(w: World, cam: Camera3D) -> void:
	var ev: String = GameState.n.get("event", "calm")
	var keeper := get_tree().get_first_node_in_group("player") as Node3D
	var birds := w.town.get_node("Birds") as TownBirds
	var gusts := w.town.get_node("Gusts") as TownGusts
	var shot := func(file: String, eye: Vector3, to: Vector3, secs: float) -> void:
		cam.look_at_from_position(w.town.to_global(eye), w.town.to_global(to), Vector3.UP)
		cam.make_current()
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < secs * 1000.0:
			GameState.n.event = ev
			keeper.global_position = w.town.to_global(Vector3(44, 1.0, 2))
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/air_%s.png" % [dir, file])
		print("QA TOWN saved ", file)
	NightClock.hold = 12.0
	await shot.call("noon", Vector3(45, 14, 12), Vector3(20, 5, -35), 14.0)
	var on: Array = birds.birds.filter(func(b): return b.st == "ground")
	print("QA AIR pigeons on the square: ", on.size(), " crows on the ridge: ", birds._count(true, "perch"))
	await shot.call("square", Vector3(53, 1.7, -14), TownBirds.SQUARE, 3.0)
	if not on.is_empty():
		for i in 2:
			var p: Vector3 = on[i * (on.size() - 1)].g.position
			await shot.call("pigeon%d" % i, p + Vector3(-1.2, 0.5, 0.9), p + Vector3.UP * 0.12, 0.1)
	birds.scatter()
	await shot.call("scatter", Vector3(56, 1.7, -14), TownBirds.SQUARE + Vector3.UP * 2.0, 0.9)
	var up: Array = birds.birds.filter(func(b): return not b.crow and b.st == "fly")
	if not up.is_empty():
		var p: Vector3 = up[0].g.position
		await shot.call("flying", p + Vector3(1.3, 0.3, 1.3), p, 0.0)
	await shot.call("roof", birds._slots[2] + Vector3(-5, 1.0, 3), birds._slots[2], 7.0)
	var ridge := birds._crow_slots[2]
	await shot.call("crows", ridge + Vector3(-6, 0.8, 3.0), ridge, 1.0)
	birds._bell(1)
	await shot.call("bell", Vector3(97, 2.0, -24), Vector3(101, 15, -48), 4.5)
	NightClock.hold = 18.5
	await shot.call("supper", Vector3(12, 9.0, -33), Vector3(14, 7.5, -48), 14.0)
	await shot.call("chimney", Vector3(19, 9.5, -43), Vector3(12, 9.8, -50.5), 1.0)
	NightClock.hold = 23.0
	await shot.call("night", Vector3(45, 14, 12), Vector3(20, 5, -35), 14.0)
	NightClock.hold = 16.0
	ev = "wind"
	GameState.n.event = ev
	var eye := Vector3(50, 1.8, -10)
	await shot.call("gust_a", eye, Vector3(45, 3.0, -20), 8.0)
	print("QA AIR wind ", Snowfall.wind, ", puffs of its own in 8 s: ", gusts.blown)
	for i in 4:
		gusts.blow(Vector3(47, 1.5, -15))
		gusts._send(gusts._roof[i], w.town.get_node("Records").transform * Vector3(0, 4.9, -1.0 - i), Vector3(1.8, 0, 0.2), 0.55, -0.35)
	await shot.call("gust_b", eye, Vector3(45, 3.0, -20), 1.1)


## [file, way, the town spot nearest where the car stands, eye and look-at in the car's space, hour]
const TRAFFIC := [
	["main", "square", Vector2(0, 1.5), Vector3(-3.6, 1.6, -5.5), Vector3(0, 0.7, 0), 15.0],
	["street", "square", Vector2(-8, 1.5), Vector3(-1.5, 2.2, 9.0), Vector3(0.5, 1.2, -8), 15.0],
	["bridge", "square", Vector2(33, 1), Vector3(5.0, 2.2, -5.0), Vector3(0, 0.6, 0), 15.0],
	["light", "square", Vector2(46, -3), Vector3(-2.6, 1.7, 6.5), Vector3(1.0, 1.4, -5), 15.0],
	["corner", "square", Vector2(75, -8), Vector3(-4.5, 1.7, -4.0), Vector3(0, 0.6, 0), 15.0],
	["maple", "maple", Vector2(3.5, -15), Vector3(-4.2, 1.7, -5.0), Vector3(0, 0.7, 0), 16.5],
	["covered", "maple", Vector2(35, -41), Vector3(-1.0, 1.7, -7.5), Vector3(0, 0.8, 0), 16.5],
	["turn", "elpam", Vector2(3, -6), Vector3(3.4, 0.7, -4.2), Vector3(0, 0.4, 0), 15.0],
	["lake", "lake", Vector2(62, 18.5), Vector3(-4.0, 1.8, -4.5), Vector3(0, 0.6, 0), 15.0],
	["roadin", "square", Vector2(-32, 1.5), Vector3(-3.5, 1.7, -6.5), Vector3(0, 0.6, 0), 15.0],
	["evening", "square", Vector2(-4, 1.5), Vector3(-3.2, 1.5, -6.0), Vector3(0, 0.7, 0), 20.5],
	["evening_back", "square", Vector2(10, 1.5), Vector3(-2.4, 1.9, 6.5), Vector3(0.6, 0.8, -6), 20.5],
]

## One of the town's cars put on `way` where it passes nearest the town spot `at`, fully there.
func _put_car(tr: TownTraffic, way: String, at: Vector2) -> Dictionary:
	var c := tr.send(way)
	var pts: PackedVector3Array = tr.ways[way].pts
	var best := 0
	for i in pts.size():
		if Vector2(pts[i].x, pts[i].z).distance_to(at) < Vector2(pts[best].x, pts[best].z).distance_to(at):
			best = i
	c.s = best * tr.step_m
	c.fade = 1.0
	c.stop = 99
	tr._drive(c, 0.01)
	c.node.reset_physics_interpolation()
	return c


func _traffic_views(w: World, cam: Camera3D) -> void:
	var tr := w.town.get_node("Traffic") as TownTraffic
	var keeper := get_tree().get_first_node_in_group("player") as Node3D
	tr.manual = true
	for k in tr.ways:   # what setting off costs in one frame: a way's first time finds the ground under it
		for c in tr.live():
			tr._put_away(c)
		var us := []
		for _i in 2:
			for c in tr.live():
				tr._put_away(c)
			var t0 := Time.get_ticks_usec()
			tr.send(k)
			us.append(Time.get_ticks_usec() - t0)
		print("QA TRAFFIC %s: sets off in %.1f ms, then %.1f ms" % [k, us[0] / 1000.0, us[1] / 1000.0])
	for t: Array in TRAFFIC:
		if OS.get_environment(ONLY_ENV) != "" and not t[0] in OS.get_environment(ONLY_ENV).split(","):
			continue
		NightClock.hold = t[5]
		keeper.global_position = w.town.to_global(Vector3(t[2].x, 1.0, t[2].y) + Vector3(0, 0, 14))
		for c in tr.live():
			tr._put_away(c)
		var c := _put_car(tr, t[1], t[2])
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 2500:
			cam.look_at_from_position(c.node.global_transform * (t[3] as Vector3), c.node.global_transform * (t[4] as Vector3), Vector3.UP)
			cam.make_current()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/traffic_%s.png" % [dir, t[0]])
		print("QA TOWN saved traffic_", t[0])


## The morning's shovelling and sweeping, and the lamps coming on (`--qa-routines`).
func _routine_views(w: World, cam: Camera3D) -> void:
	var life := w.town.get_node("Life") as TownLife
	var only := OS.get_environment("QA_TOWN_ONLY")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	player.set_physics_process(false)
	var tick := get_process_delta_time
	for place in life.chores.jobs:
		if only != "" and not String(place) in only.split(","):
			continue
		var j: Dictionary = life.chores.jobs[place]
		var P: Dictionary = TownPlaces.PLACES[place]
		var f := TownChores.along(place)
		var left := Vector3(f.z, 0, -f.x)
		var start: float = j.h0 + life.walk_hours(j.from, place, j.h0)
		NightClock.hold = start + TownChores.WORK * 0.35
		player.global_position = life.to_global(P.pos - left * 9.0 + Vector3.UP * 0.2)
		var mid := life.to_global(P.pos + f * 2.2 + Vector3.UP * 0.7)
		cam.look_at_from_position(player.global_position + Vector3.UP * 1.6, player.global_position - (mid - player.global_position), Vector3.UP)
		for i in 240:
			cam.make_current()
			await get_tree().process_frame
		cam.look_at_from_position(life.to_global(P.pos + f * 3.9 - left * 1.7 + Vector3.UP * 1.5), mid - f * 0.6, Vector3.UP)
		var t := 0.0
		var shot := 0
		while shot < 4:
			var dt: float = tick.call()
			t += dt
			NightClock.hold += dt / NightClock.DAY_HOUR
			cam.make_current()
			await get_tree().process_frame
			var u := fposmod(j.t / TownChores.LOAD, 1.0)
			if t > 2.0 and absf(u - [0.2, 0.55, 0.66, 0.85][shot]) < 0.02:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%s_%d.png" % [dir, place, shot])
				shot += 1
			if t > 30.0:
				push_error("qa routines: nobody at %s (%s; held %s, inside %s, %.2f h, %s)" % [place, life.bodies.keys(), life.held.keys(), life.homes.inside.keys(), NightClock.hold, TownFolk.where(life._folk[j.key], NightClock.hold, life.walk_hours)])
				break
		NightClock.hold = start + TownChores.WORK + 0.05   # done, leaning on it
		j.t = TownChores.LOADS * TownChores.LOAD
		var them: Guest = life.bodies.get(j.key)
		for i in 240:
			cam.make_current()
			if them:
				cam.look_at_from_position(them.to_global(Vector3(-0.9, 1.4, 2.0)), them.to_global(Vector3(0, 0.9, 0)), Vector3.UP)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_rest.png" % [dir, place])
	for v in [["dusk_street", 17.72, Vector3(-20, 2.2, 1), Vector3(40, 2.5, -2)], ["night_street", 20.0, Vector3(-20, 2.2, 1), Vector3(40, 2.5, -2)], ["noon_homes", 12.5, Vector3(12, 3, -30), Vector3(5, 2, -45)], ["dusk_homes", 17.3, Vector3(12, 3, -30), Vector3(5, 2, -45)], ["late_homes", 21.75, Vector3(12, 3, -30), Vector3(5, 2, -45)], ["dawn_street", 6.45, Vector3(-20, 2.2, 1), Vector3(40, 2.5, -2)], ["night_homes", 20.0, Vector3(12, 3, -30), Vector3(5, 2, -45)]]:
		if only != "" and not v[0] in only.split(","):
			continue
		NightClock.hold = v[1]
		player.global_position = life.to_global(v[2] - (v[3] - v[2]).normalized() * 6.0)
		cam.look_at_from_position(life.to_global(v[2]), life.to_global(v[3]), Vector3.UP)
		for i in 200:
			cam.make_current()
			await get_tree().process_frame
		var lit := w.town.get_children().filter(func(n): return n.get_script() == preload("res://scripts/lamp.gd") and n.lit()).size()
		print("LIT %s lamps %d, home %s, upstairs %s" % [v[0], lit, life.homes._at.keys(), life.homes._upstairs])
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, v[0]])
