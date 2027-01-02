# Who speaks with which voice: everybody in the game has their own (Kevin, 2026-12-25), no two the same. A name as the game knows it
# (TalkType.voice): (the voice's number in the Sound plugin's VoiceCaster list of 2026-12-25, how much faster it is played, why it fits).
# The list's own ids are in voice_ids.json. Somebody new: pick an unused number, record them, run voices.py.
W, M, G, K = 1.28, 1.32, 1.18, 1.5   # women, men, big or gruff ones, children
CAST = {
    # the keeper
    'You f': (63, W, 'the granddaughter: young, clear, silvery'), 'You m': (39, M, 'the grandson: early twenties, easy'),
    # the town
    'Rosie Albrecht': (7, W, 'warm, rounded'), 'Walt Pruitt': (64, G, 'sets each word down like a box on the counter'), 'June Okafor': (183, W, 'crisp and warm'),
    'Dot Kessler': (97, W, 'a grin in the quick words'), 'Theo Marsh': (100, M, 'low, breathy, unhurried'), 'Agnes Vale': (57, W, 'dry, exact, polite'),
    'Gus Brennan': (178, G, 'low rasp, quick'), 'Marnie Fields': (62, W, 'a full contralto, kind'), 'Frankie Doyle': (139, M, 'springy, a drumbeat under it'),
    'Ray Hollis': (145, M, 'relaxed'), 'Dell Hollis': (221, G, 'a faint burr'), 'Winnie Crane': (182, W, 'a cinema usher of 78'), 'Hilde Brunner': (69, W, 'leisurely, a fine rasp'),
    'Inspector Moss': (56, M, 'dry, each vowel cut off'), 'Ivy Renner': (50, W, 'grainy, steady'), 'Nora Finch': (47, W, 'bright, eager'), 'Chef Auguste': (217, M, 'French, nasal, firm'),
    'Dr. Ilse Brandt': (67, W, 'brisk checklists'), 'Mara Lind': (73, W, 'a teacher, clear'), 'Elias Brandt': (19, M, 'thin, dry, spaced'), 'Hazel Moss': (212, W, 'warm, slow'),
    'Otto Brun': (65, G, 'gravel, long pauses'), 'Pip Pruitt': (101, W, 'airy, dreamy'), 'Bram Holt': (36, G, 'roomy, tired'), 'Hob': (181, G, 'wheezy, easy'),
    'Taxi driver': (1107, M, 'warm low gravel, an easy neighbourly cadence'),   # 107 in the list of 2026-12-26, which is numbered anew: go by the id
    # those who come to the inn
    'Hollis': (224, G, 'low, gritty'), 'Wren': (219, W, 'springy'), 'Opal': (16, W, 'over eighty, lively creak'), 'Teodor': (142, M, 'weathered, roomy, warm'), 'Pip': (34, K, 'tight and bright'),
    'Barty': (225, M, 'quick, grainy'), 'Linnea': (211, W, 'a planetarium guide'), 'Mags': (78, W, 'a cook in her seventies, fluty'), 'Tobin': (77, M, 'buoyant, seventies'),
    'Grandma Ada': (137, W, 'warm, a creak when she laughs'), 'Bram Holloway': (116, M, 'chesty, words outrun his breath'), 'Cass Whitfield': (172, W, 'papery, clipped'),
    'Ranger Ike': (170, G, 'sun-worn, easy'), 'Tilly': (20, K, 'quick, confident'), 'Nell': (214, W, 'warm, tired'), 'Grigor': (2, G, 'gruff, impatient'), 'Professor Elspeth': (92, W, 'small voice that carries'),
    'Quill': (113, M, 'high drawl, patter'), 'Sven': (81, M, 'bright buzz'), 'Saga': (166, W, 'bright, ends in a growl'), 'Dutch Lindqvist': (138, M, 'a sportscaster'),
    'Nick': (136, G, 'Santa'), 'Mr. Bergström': (130, G, 'vast and gentle'), 'Sir Rowan': (147, M, 'big and ringing'), 'Old Pell': (5, M, 'reedy, sharing a secret'),
    'The Lady of the Pass': (107, W, 'low, satin'), 'Rudi': (93, 1.9, 'very high'), 'Mr. Flurry': (135, M, 'faultless manners'), 'Captain Kern': (8, M, 'brassy, 1938'), 'Tinsel': (163, K, 'bright and quick'),
    'Jack Frost': (120, M, 'high and breathy'), 'Master Gamm': (72, G, 'weighs each syllable'), 'Juno Marsh': (171, W, 'bright, forward'), 'The Yeti': (22, G, 'deep, close, softly humming'),
    'Old Halvard': (44, G, 'an old man of the shore'), 'Dot Haverly': (23, W, 'quick, never pauses'), 'Inge Falk': (83, W, 'an artist, airy'),
    # made-up guests, by name (guests_data.gd GENERIC)
    'Marta': (187, W, ''), 'Ines': (140, W, ''), 'Yuki': (160, W, ''), 'Odette': (143, W, ''), 'June': (159, W, ''), 'Signe': (35, 1.5, ''), 'Lena': (184, W, ''), 'Hattie': (112, W, ''), 'Dagny': (133, W, ''),
    'Rosa': (119, W, ''), 'Maren': (188, W, ''), 'Ottilie': (194, W, ''), 'Priya': (96, W, ''), 'Clementine': (0, W, ''), 'Wilhelmina': (216, W, ''), 'Fern': (207, W, ''), 'Ada-Rose': (25, W, ''),
    'Ilse': (201, W, ''), 'Nadia': (40, W, ''), 'Gus': (162, M, ''), 'Bo': (111, M, ''), 'Felix': (169, M, ''), 'Ravi': (90, M, ''), 'Aldo': (164, M, ''), 'Tomas': (156, M, ''), 'Pim': (128, M, ''),
    'Oskar': (84, M, ''), 'Emeric': (190, M, ''), 'Kofi': (205, M, ''), 'Lars': (82, G, ''), 'Benedikt': (165, M, ''), 'Henrik': (114, M, ''), 'Arvid': (110, M, ''), 'Jonas': (186, G, ''),
    'Mattias': (153, M, ''), 'Cyril': (121, M, ''),
    # the walkers in town (TownFolk.OUTFITS), by the body they wear
    'crowd1': (95, M, ''), 'crowd2': (60, W, ''), 'crowd3': (98, W, ''), 'crowd4': (204, M, ''), 'crowd5': (192, W, ''), 'crowd6': (180, W, ''), 'crowd7': (109, W, ''), 'crowd8': (91, G, ''),
    'crowd9': (193, M, ''), 'crowd10': (208, W, ''), 'crowd11': (189, W, ''), 'crowd12': (99, G, ''), 'crowd13': (179, W, ''),
    # along the road (road_people.gd), where a Tomas or a Maren is the one who stays at the inn
    'Ingrid': (134, W, ''), 'Elias': (79, M, ''), 'Hedda': (213, W, ''), 'Sigrid': (226, W, ''), 'Anton': (117, M, ''), 'Liv': (118, W, ''), 'Freya': (27, W, ''), 'Nils': (75, M, ''),
    'Finn': (32, 1.7, ''), 'Ada': (28, K, ''), 'kid Bo': (89, 1.75, ''), 'kid Wren': (43, K, ''),
    # heard but never seen: the ice cream shop's back room, and those who write to the inn (driveway.gd MAIL)
    'From the freezer': (108, M, ''), 'The Tollers': (9, W, ''), 'Valley Post': (141, M, ''), 'A traveler': (155, M, ''), 'Maplewood Falls Council': (144, M, ''), 'Seed & Sundry': (209, M, ''),
    'Old Mrs. Penn': (88, W, '')}
# The same person under another name: a clerk calling from the back (food_counter.gd), a signature.
# A little slower or faster than their kind, where two people would sound alike.
NUDGE = {'Rosie Albrecht': 1.09, 'June Okafor': 1.09, 'Gus Brennan': 1.09, 'Winnie Crane': 1.05, 'Bram Holt': 1.09, 'Teodor': 1.09, 'Sven': .91,
         'Saga': 1.09, 'Sir Rowan': .95, 'Captain Kern': .91, 'Old Halvard': .91, 'Inge Falk': .91, 'Yuki': .95, 'June': 1.05, 'Signe': 1.09,
         'Rosa': .95, 'Ilse': 1.09, 'Emeric': .95, 'Kofi': .91, 'Jonas': .91, 'crowd5': .91, 'crowd10': 1.09, 'crowd12': 1.05, 'crowd13': 1.09,
         'Nils': .91, 'Maplewood Falls Council': .91, 'Old Mrs. Penn': .95}
SAME = {'From the kitchen': 'Dot Kessler', 'From the back room': 'June Okafor', 'From the ovens': 'Rosie Albrecht', 'From the grill': 'Nora Finch', 'From the oven': 'Chef Auguste',
        'From the projection booth': 'Winnie Crane', 'From the storeroom': 'Ray Hollis', 'Hob Larkin': 'Hob', 'the Yeti': 'The Yeti',
        # Glimmer Hollow: lent by guests of the inn until they are recorded
        'Poppy Vane': 'Hattie', 'Beryl Ashdown': 'Ottilie', 'Corin Slate': 'Arvid', 'Old Dunstan': 'Benedikt', 'Tamsin Reed': 'Nadia',
        # borrowed from inn guests until they are recorded
        'Solveig Dahl': 'Maren', 'Amos Fenn': 'Henrik', 'Odile Marchand': 'Dagny', 'Percy Marchand': 'Ravi',
        # the carnival and the balloon field: lent by guests of the inn until they are recorded
        'Clementine Rook': 'Clementine', 'Percival Thistle': 'Cyril', 'Zeke Marlowe': 'Kofi', 'Bertie Crumb': 'Jonas', 'From the fryer': 'Jonas',
        'Milo Pocket': 'Pim', 'From the kettle': 'Pim', 'Delphine Waters': 'Priya', 'Captain Amelie Voss': 'Odette', 'Rufus Gale': 'Lars',
        'Tamsin Breeze': 'Signe', 'Hugo Fenn': 'Felix', 'Georgie': 'kid Wren', 'Sunny Lark': 'Fern', 'Wilhelmina Ash': 'Wilhelmina'}


def slug(name):
    return ''.join(c if c.isascii() and c.isalnum() else '_' for c in name.lower())


def rows():
    """What each one says: a plain line to settle into who they are (not used), then nonsense, chatting. Single syllables made
    nearly all of them fall into one and the same high voice."""
    return [{'start': .3, 'end': 5, 'text': "Evening. Come in, come in, it's cold out there. The kettle is on, and there's a chair by the fire."},
            {'start': 5.5, 'end': 10.5, 'text': 'Bah doo kah mee, loh nah veh goo. Tah ree poh lah, fee doh wah noo.'},
            {'start': 11, 'end': 16, 'text': 'Yah moh dee kuh, zah loo beh nah. Hoh pee gah roh, juh lah tee moh.'},
            {'start': 16.5, 'end': 21.5, 'text': 'Vah nee koh duh, ruh bah lee foo. Woh tah meh goo, pah doh nee lah.'}]


assert len({v[0] for v in CAST.values()}) == len(CAST) == len({slug(n) for n in CAST}), 'two people share a voice'
