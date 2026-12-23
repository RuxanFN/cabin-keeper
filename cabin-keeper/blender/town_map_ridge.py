"""The top of the ridge behind the town (town_map.py draws it, build_road.py meets it behind the falls), over the town's ground."""
import numpy as np
def crest(px): return 6.6 + 1.2 * np.sin(np.asarray(px, float) * .11) + .8 * np.sin(np.asarray(px, float) * .27 + 1)
from falls_course import _line
# the town's river, in the town's own space (Godot x, z): from the falls to the pond. town_map.py lays its bed and water, build_river.py its clay banks and ice.
RIVER = _line([(50, -80.5), (49, -74), (46, -66), (42, -57), (38.5, -48), (36.5, -41), (35, -32), (33.5, -20), (32.8, -9), (33, 0), (34.5, 8), (39, 15), (45, 20), (51, 24.5), (54, 27)], 1.0)
