"""Build game/amb/: a looping bed for each kind of place, and the short sounds dropped over it
now and then (see nannysounds.lua), from free recordings on OpenGameArt downloaded into one
folder: single files in dl/, archives unpacked into x/<archive name>/. Sources in CREDITS.

A bed is LENGTH seconds of stereo: each layer strings random stretches of its recordings
together with crossfades, the layers are mixed at their gains, scattered sounds are dropped in,
and the end is crossfaded into the start so the loop has no seam.

  python nannysounds/make_ambience.py <download folder> [ffmpeg [bed ...]]
  (naming beds rebuilds only those, and no spots)
"""
import array
import glob
import math
import os
import random
import shutil
import subprocess
import sys

RATE = 32000
LENGTH = 90.0        # s, each bed
XF = 3.0             # s, every crossfade
SEG = (12.0, 30.0)   # s, the stretch taken from a long recording
LOUD = 0.08          # RMS of a finished bed, of full scale
QUALITY = '2'        # libvorbis -q:a for beds; spots use 3

D, X = 'dl/', 'x/'
WIND = [D + 'wind[1-5].wav', D + 'wind_background_noise_2.wav']
CRICKETS = [D + 'crickets_1.mp3', X + 'swamp_sounds/cricket_*.ogg']
GUSTS = [X + 'wind/wind/Wind*.ogg', D + 'wind_0.ogg', D + 'wind_woosh_loop.ogg']
FIRE = [D + 'fire_pagdev.wav', D + 'fire-1.wav']
SMITH = [D + 'forger_0.ogg', D + 'blacksmithhammer.wav']
STEPS = [X + '*DifferentSteps_0/stone01.ogg', X + '*DifferentSteps_0/wood0[1-3].ogg',
         D + 'full_steps_stereo.ogg']
HOOVES = [X + 'archive_2/ground.mp3', X + 'archive_2/hall.mp3', X + 'archive_2/blocky.mp3']
CROWD = [D + 'crowd_shouting_0.ogg']
FAR = 'highpass=f=180,lowpass=f=600,aecho=0.8:0.6:70|130:0.35|0.25'   # voices far off, no words
COINS = [X + 'coins/*']
BED_LOUD = {'indoors': 0.035, 'hall': 0.022, 'town': 0.055, 'town_night': 0.05, 'town_morning': 0.05,
            'town_evening': 0.05, 'uncharted': 0.06,
            'church': 0.06, 'chapel': 0.06, 'shop': 0.035, 'heal': 0.04}
INTRO, OVER = 4.0, 0.3   # s: <bed>_in.ogg fades the bed in, then overlaps the loop's start

# the echo a bed is heard in: reverb time, how dark, how much of it
SPACE = {'church': {'rt60': 4.5, 'dark': 0.35, 'wet': 0.8},
         'chapel': {'rt60': 4.0, 'dark': 0.2, 'wet': 0.8},
         'hall': {'rt60': 2.2, 'dark': 0.3, 'wet': 0.7},
         'heal': {'rt60': 3.5, 'dark': 0.25, 'wet': 0.6}}
BED_SPACE = {'church': 'church', 'chapel': 'chapel', 'hall': 'hall', 'heal': 'heal'}

# bed -> layers: ('bed', patterns, gain) runs throughout, ('scatter', patterns, gain, per minute),
# ('loop', patterns, gain) one short loop repeated whole, for what keeps time like a clock
BEDS = {
    'forest': [('bed', [X + 'forest_birds/*/Raw/Forest *.wav', D + 'Forest_Ambience.mp3'], 1.0),
               ('bed', [D + 'wind_background_noise_2.wav'], 0.3),
               ('scatter', [D + 'tree_creak_0.ogg'], 0.35, 0.7)],
    'forest_night': [('bed', [D + 'forest.ogg'], 0.8), ('bed', CRICKETS, 0.55),
                     ('bed', [D + 'wind_background_noise_2.wav'], 0.25),
                     ('scatter', [D + 'tree_creak_0.ogg'], 0.3, 0.5)],
    'plain': [('bed', WIND, 1.0), ('bed', WIND, 0.5),
              ('bed', [D + 'birds-isaiah658_0.ogg', D + 'koertes-ccby-birdsongloop16s.ogg'], 0.12,
               'highpass=f=1500,lowpass=f=6000')],
    # morning: the dawn chorus, louder than the day's; evening: the birds thin and the crickets start
    'forest_morning': [('bed', [X + 'forest_birds/*/Raw/Forest *.wav', D + 'Forest_Ambience.mp3'], 1.0),
                       ('bed', [D + 'birds-isaiah658_0.ogg', D + 'koertes-ccby-birdsongloop16s.ogg'], 0.5),
                       ('bed', [D + 'wind_background_noise_2.wav'], 0.15)],
    'forest_evening': [('bed', [X + 'forest_birds/*/Raw/Forest *.wav', D + 'Forest_Ambience.mp3'], 0.6),
                       ('bed', CRICKETS, 0.3), ('bed', [D + 'wind_background_noise_2.wav'], 0.3),
                       ('scatter', [D + 'tree_creak_0.ogg'], 0.3, 0.6)],
    'plain_morning': [('bed', WIND, 0.8),
                      ('bed', [D + 'birds-isaiah658_0.ogg', D + 'koertes-ccby-birdsongloop16s.ogg'], 0.35,
                       'highpass=f=1200')],
    'plain_evening': [('bed', WIND, 1.0), ('bed', CRICKETS, 0.3),
                      ('bed', [D + 'birds-isaiah658_0.ogg'], 0.06, 'highpass=f=1500,lowpass=f=6000')],
    'town_morning': [('bed', CROWD, 0.3, FAR), ('bed', WIND, 0.15, 'lowpass=f=300'),
                     ('bed', [D + 'birds-isaiah658_0.ogg'], 0.15, 'highpass=f=2000'),
                     ('scatter', STEPS, 0.35, 2.5, 'lowpass=f=2500')],
    'town_evening': [('bed', CROWD, 0.4, FAR), ('bed', CROWD, 0.25, 'highpass=f=150,lowpass=f=450'),
                     ('bed', WIND, 0.12, 'lowpass=f=300'), ('bed', CRICKETS, 0.12, 'lowpass=f=3000'),
                     ('scatter', STEPS, 0.3, 2.5, 'lowpass=f=2500')],
    'plain_night': [('bed', CRICKETS, 0.8), ('bed', [D + 'insekt001.flac'], 0.25),
                    ('bed', WIND, 0.35)],
    'swamp': [('bed', [X + 'swamp_sounds/atmosphere_*.ogg'], 0.9),
              ('bed', [X + 'swamp_sounds/bug_*.ogg', X + 'swamp_sounds/fly_[23].ogg',
                       X + 'swamp_sounds/cicada_*.ogg'], 0.45),
              ('scatter', [X + 'swamp_sounds/bubbling_*.ogg'], 0.5, 1.5),
              ('scatter', [X + 'swamp_sounds/beast_*.ogg'], 0.25, 0.3)],
    'swamp_night': [('bed', [X + 'swamp_sounds/atmosphere_*.ogg'], 0.8), ('bed', CRICKETS, 0.6),
                    ('scatter', [X + 'swamp_sounds/bubbling_*.ogg'], 0.5, 1.5)],
    'cave': [('bed', [D + 'dark_cavern_ambient_00[12].ogg', D + 'dungeon_ambient_1_0.ogg',
                      D + 'Forgoten_tombs_1.mp3'], 1.0),
             ('bed', [D + 'atmosbasement.mp3_.flac'], 0.45)],
    'water': [('bed', [D + 'River_at_8pm.mp3', X + 'stream-waterfall/*/stream[1-7].ogg',
                       X + 'ambient_mountains_forest_river_waterfall_wind/*/amb_river.flac'], 1.0),
              ('bed', WIND, 0.2)],
    'sea': [('bed', [D + 'VistulaShort_0.mp3'], 1.0), ('bed', WIND, 0.4),
            ('scatter', [D + 'wave_0[1-4]_cc0-*.flac'], 0.6, 2.5)],
    'heights': [('bed', [D + 'wind[1-5].wav', D + 'strong_wind_blowing_0.mp3'], 1.0),
                ('scatter', GUSTS, 0.5, 1.2)],
    'snow': [('bed', [D + 'storm_arwen_2022.flac'], 0.9), ('bed', [D + 'wind[1-5].wav'], 0.6)],
    'desert': [('bed', WIND, 0.8), ('scatter', GUSTS, 0.4, 0.8)],
    # a calm town: people talking streets away, someone walking past, the smithy, air held
    # between walls; carts, horses, dogs and the bell come as spots
    'town': [('bed', CROWD, 0.5, FAR), ('bed', CROWD, 0.35, 'highpass=f=150,lowpass=f=450'),
             ('bed', WIND, 0.1, 'lowpass=f=300'),
             ('scatter', STEPS, 0.35, 4.0, 'lowpass=f=2500'), ('scatter', SMITH, 0.2, 0.8, 'lowpass=f=1800')],
    # a shop: a clock, a small fire, the street through the wall
    'shop': [('loop', [D + 'ticking_clock.wav'], 0.3, 'lowpass=f=5000'), ('bed', FIRE, 0.2),
             ('bed', WIND, 0.15, 'lowpass=f=160'), ('bed', CROWD, 0.12, 'highpass=f=150,lowpass=f=350')],
    'town_night': [('bed', WIND, 0.8), ('bed', CRICKETS, 0.2, 'lowpass=f=3000')],
    # a single room: its air and a fire
    'indoors': [('bed', WIND, 0.2, 'lowpass=f=160'), ('bed', FIRE, 0.45)],
    # a large hall: still air, steps and doors far off, all in a long echo
    'hall': [('bed', WIND, 0.25, 'lowpass=f=120'),
             ('scatter', STEPS, 0.5, 3.0, 'lowpass=f=2500'),
             ('scatter', [X + 'kenney/doorClose_[1-4].ogg'], 0.35, 0.8, 'lowpass=f=2000')],
    # a church: chant in a long, bright echo; an unholy chapel: chant and something wrong
    'church': [('bed', [D + 'chant_0.ogg', D + 'WendaleAbbey.ogg'], 1.0),
               ('bed', [D + 'Heavenly_Loop_0.ogg'], 0.25)],
    'chapel': [('bed', [D + 'evil_temple.ogg', D + 'catacombs_in_game.ogg'], 1.0),
               ('bed', [X + 'independent_nu_ljudbank-atmosphere_moody/*/atmoseerie0*.flac'], 0.35)],
    # off the map: open wind with something low and dark far under it
    'uncharted': [('bed', WIND, 0.7),
                  ('bed', [X + 'independent_nu_ljudbank-atmosphere_moody/*/atmoseerie0*.flac'], 0.25,
                   'lowpass=f=700'),
                  ('bed', [D + 'low-rumbling-176033.mp3'], 0.2),
                  ('scatter', GUSTS, 0.35, 0.8)],
    # a place that heals, whatever kind: played over its own bed, a warm hum and a soft chime now
    # and then, made here
    'heal': [('synth', 'pad', 1.0), ('synth', 'chimes', 0.5)],
    'unholy': [('bed', [X + 'independent_nu_ljudbank-atmosphere_moody/*/atmoseerie0*.flac',
                        D + 'freezer_0.ogg'], 1.0),
               ('scatter', [X + 'backgrounds_0/Background Growl.mp3'], 0.3, 0.3)],
}

# spot set -> parts: ('files', patterns, longest[, filter]) or ('make', what, how many). The
# short sounds the module drops over a bed while you stay; a space name echoes them.
SPOTS = {
    'birds': [('files', [X + 'forest_birds/*/Forest Birds [0-9]*.wav', X + 'amb_bird_cricket_frog/*/amb_bird_*.flac',
                         X + 'birdsCrickets/*/bird.wav', X + 'birdsCrickets/*/bird2.wav'], 6.0)],
    'night': [('files', [X + 'birdsCrickets/*/birdNight.wav', X + 'birdsCrickets/*/frog.wav',
                         X + 'amb_bird_cricket_frog/*/amb_frog_1.flac', X + 'birdsCrickets/*/cricket2.wav'], 4.0)],
    'frogs': [('files', [X + 'birdsCrickets/*/frog.wav', X + 'amb_bird_cricket_frog/*/amb_frog_1.flac',
                         X + 'swamp_sounds/bubbling_[13].ogg'], 5.0)],
    'drip': [('files', [D + 'amb_waterdrip_[1-4].flac'], 3.0)],
    'wave': [('files', [D + 'wave_0[1-4]_cc0-*.flac'], 5.0)],
    'gust': [('files', GUSTS, 6.0)],
    'growl': [('files', [X + 'backgrounds_0/Background Growl.mp3', X + 'swamp_sounds/beast_*.ogg'], 6.0)],
    'creak': [('files', [X + 'kenney/creak[123].ogg', X + 'kenney/doorClose_[1-4].ogg', D + 'tree_creak_0.ogg'], 3.0)],
    'town': [('make', 'cart', 5), ('make', 'horse', 5), ('make', 'steps', 4),
             ('files', [X + 'dog/Dog/Dog Bark [12].wav', D + 'dog_barking.wav'], 3.0, 'lowpass=f=2500'),
             ('files', [D + 'churchbell.flac'], 4.6, 'lowpass=f=3000'),
             ('files', SMITH, 3.0, 'lowpass=f=4000')],
    'hall': [('files', STEPS, 4.0, 'lowpass=f=2500'), ('files', [X + 'kenney/doorClose_[1-4].ogg'], 2.0)],
    'shop': [('files', COINS, 1.2), ('files', [X + 'kenney/creak[123].ogg'], 2.0),
             ('files', [X + '*DifferentSteps_0/wood0[1-3].ogg'], 3.0, 'lowpass=f=3000')],
    # a sale: played by the module when you buy or sell
    'coins': [('files', COINS, 1.2)],
}
SPOT_SPACE = {'hall': 'hall'}

CREDITS = """The ambience under game/amb/, put together by make_ambience.py from:

  TinyWorlds, Forest Ambience (CC0): https://opengameart.org/content/forest-ambience
  pauliuw, Forest bird sounds and Background voices (CC0):
    https://opengameart.org/content/forest-bird-sounds  https://opengameart.org/content/background-voices
  isaiah658, Ambient Bird Sounds (CC0): https://opengameart.org/content/ambient-bird-sounds
  koertes, Birdsong background loop (CC-BY 3.0):
    https://opengameart.org/content/birdsong-background-loop
  Tim Mortimer, Chirp loop (CC-BY 3.0): https://opengameart.org/content/chirp-loop
  Independent.nu, Dripping water loop (CC0): https://opengameart.org/content/dripping-water-loop
  Independent.nu, 4 Atmospheric ghostly loops (CC0):
    https://opengameart.org/content/4-atmospheric-ghostly-loops
  HaelDB, Creepy Forest (F) (OGA-BY 3.0): https://opengameart.org/content/creepy-forest-f
  Wolfgang_, Crickets Ambient Noise (CC0): https://opengameart.org/content/crickets-ambient-noise-loopable
  aj-0, Bird, cricket, frog and mosquito sounds (CC0):
    https://opengameart.org/content/birdcricketfrog-and-mosquito-sounds
  Blender Foundation, sounds from Yo Frankie! put up by lamoot: Ambient Bird, Cricket and Frog;
    Ambient Water Drips; Ambient Mountain, River, Wind and Forest and Waterfall (CC-BY 3.0):
    https://opengameart.org/content/ambient-bird-cricket-and-frog
    https://opengameart.org/content/ambient-water-drips
    https://opengameart.org/content/ambient-mountain-river-wind-and-forest-and-waterfall
  LokiF, Swamp Environment Audio (CC0): https://opengameart.org/content/swamp-environment-audio
  Paul Wortmann, Dark Cavern Ambient (CC0): https://opengameart.org/content/dark-cavern-ambient
  JaggedStone, Loopable Dungeon Ambience (CC0): https://opengameart.org/content/loopable-dungeon-ambience
  kindland, Forgoten tomb ambience (CC0): https://opengameart.org/content/forgoten-tomb-ambience
  congusbongus, Abandoned passages (CC0):
    https://opengameart.org/content/abandoned-passages-horror-ambience-loop
  RandomMind, Sea and river wave sounds (CC0): https://opengameart.org/content/sea-and-river-wave-sounds
  RawGames, River at 8pm (CC0): https://opengameart.org/content/river-at-8pm
  kurt, Stream Sounds (CC-BY 3.0): https://opengameart.org/content/stream-sounds
  jasinski and transitking, Beach Ocean Waves and Water Waves, from Freesound (CC0):
    https://opengameart.org/content/beach-ocean-waves  https://opengameart.org/content/water-waves
  lukerustltd, wind1 (CC0): https://opengameart.org/content/wind1
  bashar3a, Mild Wind Background Noise (CC0): https://opengameart.org/content/mild-wind-background-noise
  IgnasD, Wind (CC0): https://opengameart.org/content/wind
  SketchMan3, wind whoosh loop (CC0): https://opengameart.org/node/98839
  sharm, Breeze (CC-BY 3.0): https://opengameart.org/content/breeze
  Flixberry Entertainment, Strong Wind Blowing (CC-BY 4.0):
    https://opengameart.org/content/strong-wind-blowing
  Tsorthan Grove, Storm Arwen 2022 (CC0): https://opengameart.org/node/151172
  Musheran, Low Rumbling (CC0): https://opengameart.org/content/low-rumbling
  AntumDeluge, Tree Creaking and Fire Crackling (CC0):
    https://opengameart.org/content/tree-creaking  https://opengameart.org/content/fire-crackling
  pagdev, Fireplace Sound loop (CC0): https://opengameart.org/content/fireplace-sound-loop
  christislord, Chant (CC0): https://opengameart.org/content/chant
  Yubatake, Wendale Abbey (CC-BY 4.0): https://opengameart.org/content/wendale-abbey
  isaiah658, Heavenly Loop (CC0): https://opengameart.org/node/76208
  HaelDB, Evil temple Ambiance loop, Dog barking and Random Sounds Samples (OGA-BY 3.0):
    https://opengameart.org/content/evil-temple-ambiance-loop
    https://opengameart.org/content/dog-barking-mono  https://opengameart.org/content/random-sounds-samples
  beardalaxy, Catacombs Chanting Loop (CC0): https://opengameart.org/node/165326
  pauliuw, Dog sounds (CC0): https://opengameart.org/content/dog-sounds
  Ulrich Metzner, Church Bell, cut by qubodup (CC-BY-SA 3.0): https://opengameart.org/node/3481
    (the town's spot sounds made with it are shared under CC-BY-SA 3.0 too)
  TinyWorlds, Different steps on wood, stone, leaves, gravel and mud (CC0):
    https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud
  congusbongus, Horse gallop on different surfaces (CC-BY 4.0): https://opengameart.org/node/167525
    after D4XX (CC0), Twigy233 (CC-BY 4.0) and moodyfingers (CC-BY 4.0) on Freesound
  themightyglider, Hammer on Anvil (CC0): https://opengameart.org/content/hammer-on-anvil
  vishwajai, Blacksmith's Hammer (CC0): https://opengameart.org/content/blacksmiths-hammer
  Kenney, 50 RPG sound effects: creaks, doors and coins (CC0): https://kenney.nl/assets/rpg-audio
  StarNinjas, Crowd Shouting/Speaking Ambience (CC0):
    https://opengameart.org/content/crowd-shoutingspeaking-ambience
  bart, Ticking Clock (CC0): https://opengameart.org/content/ticking-clock
  artisticdude, RPG Sound Pack: coins (CC0): https://opengameart.org/content/rpg-sound-pack

The sounds here are changed from the originals: cut, layered, crossfaded and levelled.
"""

# ---- sources ----

def files(root, patterns):
    out = []
    for p in patterns:
        out += sorted(glob.glob(os.path.join(root, p)))
    if not out:
        sys.exit('nothing matches %s' % patterns)
    return out

def duration(ffmpeg, path):
    probe = ffmpeg.replace('ffmpeg', 'ffprobe')
    r = subprocess.run([probe, '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0',
                        path], capture_output=True, text=True)
    try:
        return float(r.stdout.strip())
    except ValueError:
        return 0.0

def decode(ffmpeg, path, start=0.0, dur=None, channels=2, af=None):
    """floats at RATE, interleaved when stereo, through ffmpeg filter af when given"""
    cmd = [ffmpeg, '-v', 'error', '-ss', '%g' % start, '-i', path]
    if dur:
        cmd += ['-t', '%g' % dur]
    if af:
        cmd += ['-af', af]
    cmd += ['-ac', str(channels), '-ar', str(RATE), '-f', 's16le', '-']
    raw = subprocess.run(cmd, capture_output=True, check=True).stdout
    s = array.array('h', raw)
    if sys.byteorder == 'big':
        s.byteswap()
    return [x / 32768.0 for x in s]

def rms(s):
    return math.sqrt(sum(x * x for x in s) / len(s)) if s else 0.0

def level(s, target):
    r = rms(s)
    return [x * target / r for x in s] if r > 1e-5 else s

# ---- a bed ----

def crossfade_into(out, seg, xf):
    """append stereo seg to out, its first xf frames over out's last, equal power"""
    n = min(xf, len(out) // 2, len(seg) // 2)
    base = len(out) - 2 * n
    for i in range(n):
        a = math.cos(i / n * math.pi / 2)
        b = math.sin(i / n * math.pi / 2)
        for c in (0, 1):
            out[base + 2 * i + c] = out[base + 2 * i + c] * a + seg[2 * i + c] * b
    out.extend(seg[2 * n:])

def layer_bed(ffmpeg, rnd, paths, durs, frames, af=None):
    """random stretches of the recordings, crossfaded, until frames are filled"""
    out, bag, xf = [], [], int(XF * RATE)
    while len(out) < 2 * frames:
        if not bag:
            bag = list(range(len(paths)))
            rnd.shuffle(bag)
        i = bag.pop()
        d = durs[i]
        take = min(d, rnd.uniform(*SEG))
        start = rnd.uniform(0, max(0.0, d - take))
        seg = level(decode(ffmpeg, paths[i], start, take, af=af), 0.1)
        if len(seg) < 2 * xf * 2:
            # a short loop: repeat it to a useful length
            reps = int(2 * xf * 3 / max(2, len(seg))) + 1
            seg = seg * reps
        if out:
            crossfade_into(out, seg, xf)
        else:
            out.extend(seg)
    return out[:2 * frames]

def scatter(ffmpeg, rnd, paths, frames, per_min, out, gain, af=None):
    n = max(1, int(round(per_min * frames / RATE / 60)))
    shots = [level(decode(ffmpeg, p, 0, 6.0, af=af), 0.1) for p in paths]
    for _ in range(n):
        s = rnd.choice(shots)
        g = gain * rnd.uniform(0.4, 1.0)
        pan = rnd.uniform(-0.7, 0.7)
        gl, gr = g * math.sqrt((1 - pan) / 2) * 1.41, g * math.sqrt((1 + pan) / 2) * 1.41
        at = 2 * rnd.randrange(0, frames)
        for j in range(0, len(s) - 1, 2):
            k = (at + j) % len(out)
            m = (s[j] + s[j + 1]) / 2
            out[k] += m * gl
            out[k + 1] += m * gr

def make_bed(ffmpeg, root, name, layers, rnd):
    frames = int((LENGTH + XF) * RATE)
    mixl = [0.0] * (2 * frames)
    for spec in layers:
        if spec[0] == 'synth':
            lay = SYNTH[spec[1]](rnd, frames)
            for i in range(len(mixl)):
                mixl[i] += lay[i] * spec[2]
            continue
        paths = files(root, spec[1])
        if spec[0] == 'bed':
            durs = [duration(ffmpeg, p) for p in paths]
            lay = layer_bed(ffmpeg, rnd, paths, durs, frames, spec[3] if len(spec) > 3 else None)
            g = spec[2]
            for i in range(len(mixl)):
                mixl[i] += lay[i] * g
        elif spec[0] == 'loop':
            continue
        else:
            scatter(ffmpeg, rnd, paths, frames, spec[3], mixl, spec[2], spec[4] if len(spec) > 4 else None)
    if name in BED_SPACE:
        mixl = in_space(ffmpeg, mixl, BED_SPACE[name])[:2 * frames]
    # the end over the start: the last XF seconds fade into the first, then the tail goes
    n, body = int(XF * RATE), int(LENGTH * RATE)
    for i in range(n):
        a = math.sin(i / n * math.pi / 2)
        b = math.cos(i / n * math.pi / 2)
        for c in (0, 1):
            mixl[2 * i + c] = mixl[2 * i + c] * a + mixl[2 * (body + i) + c] * b
    mixl = mixl[:2 * body]
    # a kept beat goes in after the seam, so its ticks are never doubled there
    for spec in layers:
        if spec[0] == 'loop':
            s = level(decode(ffmpeg, files(root, spec[1])[0], af=spec[3] if len(spec) > 3 else None), 0.1)
            for i in range(len(mixl)):
                mixl[i] += s[i % len(s)] * spec[2]
    out = level(mixl, BED_LOUD.get(name, LOUD))
    return [math.tanh(x * 1.1) / 1.1 if abs(x) > 0.6 else x for x in out]

def intro(bed):
    """the bed's last INTRO seconds rising from silence, then its first OVER seconds dying away:
    played before the loop, which starts as the intro reaches its end"""
    n, o = int(INTRO * RATE), int(OVER * RATE)
    s = bed[-2 * n:] + bed[:2 * o]
    for i in range(n + o):
        g = math.sin(i / n * math.pi / 2) ** 2 if i < n else 1 - (i - n) / o
        s[2 * i] *= g
        s[2 * i + 1] *= g
    return s

# ---- echo ----

def impulse(sp, seed):
    """a made-up stereo room: decaying noise, a little different in each ear, darker as it dies"""
    rnd = random.Random(seed)
    n = int(sp['rt60'] * RATE)
    out, y = [0.0] * (2 * n), [0.0, 0.0]
    for i in range(n):
        t = i / RATE
        k = sp['dark'] * (1 - 0.6 * t / sp['rt60'])
        for c in (0, 1):
            y[c] += k * (rnd.gauss(0, 1) - y[c])
            out[2 * i + c] = y[c] * math.exp(-6.91 * t / sp['rt60']) * 0.12
    return out

def in_space(ffmpeg, s, space):
    """stereo s through the space's echo, dry and wet mixed, as long as s"""
    sp = SPACE[space]
    tmp = os.path.join(os.path.dirname(os.path.abspath(__file__)), '_space')
    os.makedirs(tmp, exist_ok=True)
    src, ir, dst = (os.path.join(tmp, f) for f in ('src.wav', 'ir.wav', 'dst.wav'))
    write(src, s, 2)
    write(ir, impulse(sp, space), 2)
    subprocess.run([ffmpeg, '-v', 'error', '-y', '-i', src, '-i', ir, '-filter_complex',
                    '[0]asplit[d][x];[x][1]afir=dry=1:wet=1:irnorm=-1[w];'
                    '[d][w]amix=inputs=2:weights=%g %g:normalize=0,alimiter=limit=0.95'
                    % (1 - sp['wet'] * 0.6, sp['wet']), dst], check=True)
    out = decode(ffmpeg, dst)
    shutil.rmtree(tmp)
    return out + [0.0] * max(0, len(s) - len(out))

# ---- beds made here ----

# a major chord low in the voice, A with E and C sharp
PAD_NOTES = (110.0, 164.81, 220.0, 277.18, 329.63)
CHIME_NOTES = (659.25, 739.99, 880.0, 987.77, 1108.73, 1318.51)   # A major pentatonic, high

def pad(rnd, frames):
    """stereo: the chord in soft sines, each note swelling on its own slow breath, a little
    apart in the two ears"""
    out = [0.0] * (2 * frames)
    for f in PAD_NOTES:
        g = 0.5 if f < 200 else 0.3
        per, ph = rnd.uniform(9.0, 21.0), rnd.uniform(0, 2 * math.pi)
        for c, df in ((0, -0.12), (1, 0.12)):
            w, p = 2 * math.pi * (f + df) / RATE, rnd.uniform(0, 2 * math.pi)
            for i in range(frames):
                breath = 0.55 + 0.45 * math.sin(2 * math.pi * i / RATE / per + ph)
                out[2 * i + c] += math.sin(w * i + p) * g * breath
    return out

def chime(f, n):
    """one struck note: the tone and two faint bright partials, dying away"""
    out = [0.0] * n
    for k, a, d in ((1.0, 1.0, 1.6), (2.76, 0.25, 0.6), (5.4, 0.1, 0.25)):
        w = 2 * math.pi * f * k / RATE
        for i in range(n):
            t = i / RATE
            out[i] += math.sin(w * i) * a * math.exp(-t / d) * min(1.0, t / 0.004)
    return out

def chimes(rnd, frames):
    """a soft chime, sometimes two notes, every 10 to 20 s, panned about"""
    out, at = [0.0] * (2 * frames), rnd.uniform(2.0, 8.0)
    n = int(5.0 * RATE)
    while at < frames / RATE:
        for j in range(rnd.choice((1, 1, 2))):
            s = chime(rnd.choice(CHIME_NOTES), n)
            pan, g = rnd.uniform(-0.6, 0.6), rnd.uniform(0.5, 1.0)
            gl, gr = g * math.sqrt((1 - pan) / 2) * 1.41, g * math.sqrt((1 + pan) / 2) * 1.41
            start = int((at + j * rnd.uniform(0.3, 0.6)) * RATE)
            for i, x in enumerate(s):
                k = (start + i) % frames
                out[2 * k] += x * gl
                out[2 * k + 1] += x * gr
        at += rnd.uniform(10.0, 20.0)
    return out

SYNTH = {'pad': pad, 'chimes': chimes}

# ---- spots made here ----

def hooves(ffmpeg, root):
    """single hoof strikes cut from recordings of a gallop"""
    out = []
    for path in files(root, HOOVES):
        s = decode(ffmpeg, path, channels=1)
        fr = RATE // 200
        env = [max(abs(x) for x in s[i:i + fr]) for i in range(0, len(s) - fr, fr)]
        top = max(env, default=0)
        last = -100
        for i in range(4, len(env)):
            if env[i] > 0.35 * top and env[i] > 2.5 * max(env[i - 4:i]) and i - last >= 12:
                a = i * fr - fr
                piece = s[a:a + int(0.09 * RATE)]
                peak = max(abs(x) for x in piece) or 1
                out.append([x / peak * (1 - j / len(piece)) ** 2 for j, x in enumerate(piece)])
                last = i
    if not out:
        sys.exit('no hoof strikes found')
    return out

def passing(rnd, mono_layers, dur):
    """mono layers made into something passing by: louder in the middle, moving across"""
    n = int(dur * RATE)
    mixm = [0.0] * n
    for lay in mono_layers:
        for i in range(min(n, len(lay))):
            mixm[i] += lay[i]
    left_to_right = rnd.random() < 0.5
    out = [0.0] * (2 * n)
    for i in range(n):
        t = i / n
        g = 1 / (1 + ((t - 0.5) / 0.2) ** 2)
        pan = (2 * t - 1) * 0.85 * (1 if left_to_right else -1)
        out[2 * i] = mixm[i] * g * math.sqrt((1 - pan) / 2) * 1.41
        out[2 * i + 1] = mixm[i] * g * math.sqrt((1 + pan) / 2) * 1.41
    return out

def walk(rnd, hits, n, gait, step, jitter, gain):
    """hits laid out in a gait: offsets within each step, repeated"""
    out = [0.0] * n
    t = rnd.uniform(0, step)
    while t < n / RATE:
        for off in gait:
            at = int((t + off + rnd.uniform(-jitter, jitter)) * RATE)
            h = rnd.choice(hits)
            g = gain * rnd.uniform(0.6, 1.0)
            for j, x in enumerate(h):
                if 0 <= at + j < n:
                    out[at + j] += x * g
        t += step
    return out

def lowpass(s, k):
    y, out = 0.0, []
    for x in s:
        y += k * (x - y)
        out.append(y)
    return out

def make_spot(ffmpeg, root, what, rnd, cache):
    if 'hooves' not in cache:
        cache['hooves'] = hooves(ffmpeg, root)
        cache['creaks'] = [decode(ffmpeg, p, 0, 1.5, 1) for p in files(root, [X + 'kenney/creak[123].ogg'])]
        cache['steps'] = [decode(ffmpeg, p, 0, 1.0, 1) for p in files(root, [X + '*DifferentSteps_0/stone01.ogg',
                                                                           X + '*DifferentSteps_0/gravel.ogg'])]
    dur = rnd.uniform(7.0, 10.0)
    n = int(dur * RATE)
    step = rnd.uniform(1.0, 1.25)
    horse = walk(rnd, cache['hooves'], n, (0.0, 0.27 * step, 0.5 * step, 0.77 * step), step, 0.015, 0.8)
    if what == 'horse':
        return passing(rnd, [lowpass(horse, 0.5)], dur)
    if what == 'steps':
        # someone walking by: the steps of one foot, then the other
        hits = cache['steps']
        pace = rnd.uniform(0.5, 0.6)
        feet = walk(rnd, hits, n, (0.0,), pace, 0.02, 0.6)
        return passing(rnd, [lowpass(feet, 0.4)], dur)
    # a cart: the horse, wooden wheels rumbling over stones, and the odd creak
    rumble, y = [0.0] * n, 0.0
    bumps = 0.0
    for i in range(n):
        y += 0.02 * (rnd.gauss(0, 1) - y)
        if rnd.random() < 14 / RATE:
            bumps = rnd.uniform(0.3, 1.0)
        bumps *= 0.9993
        rumble[i] = y * (0.5 + bumps) * 2.2
    for _ in range(int(dur / 1.5)):
        c = rnd.choice(cache['creaks'])
        at = rnd.randrange(0, max(1, n - len(c)))
        for j, x in enumerate(c):
            rumble[at + j] += x * 0.25
    return passing(rnd, [horse, lowpass(rumble, 0.25)], dur)

# ---- output ----

def write(path, samples, channels):
    a = array.array('h', (max(-32767, min(32767, int(x * 32767))) for x in samples))
    if sys.byteorder == 'big':
        a.byteswap()
    import wave
    with wave.open(path, 'wb') as w:
        w.setnchannels(channels)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(a.tobytes())

def encode(ffmpeg, src, dst, q):
    subprocess.run([ffmpeg, '-v', 'error', '-y', '-i', src, '-c:a', 'libvorbis', '-q:a', q, dst],
                   check=True)

def main(root, ffmpeg, only=None):
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, 'game', 'amb')
    if not only:
        if os.path.isdir(out):
            shutil.rmtree(out)
        os.makedirs(out)
    tmp = os.path.join(out, '_tmp.wav')
    total = 0
    for name, layers in BEDS.items():
        if only and name not in only:
            continue
        bed = make_bed(ffmpeg, root, name, layers, random.Random(name))
        write(tmp, bed, 2)
        p = os.path.join(out, name + '.ogg')
        encode(ffmpeg, tmp, p, QUALITY)
        total += os.path.getsize(p)
        print('%-14s %4d kB' % (name, os.path.getsize(p) // 1024))
        write(tmp, intro(bed), 2)
        p = os.path.join(out, name + '_in.ogg')
        encode(ffmpeg, tmp, p, QUALITY)
        total += os.path.getsize(p)
    cache = {}
    for name, parts in ({} if only else SPOTS).items():
        d = os.path.join(out, 'spot_' + name)
        os.makedirs(d)
        rnd = random.Random('spot_' + name)
        made = []      # (samples, channels)
        for part in parts:
            if part[0] == 'make':
                made += [(make_spot(ffmpeg, root, part[1], rnd, cache), 2) for _ in range(part[2])]
                continue
            for path in files(root, part[1]):
                s = decode(ffmpeg, path, 0, part[2], 1, af=part[3] if len(part) > 3 else None)
                fade = min(len(s), int(0.3 * RATE))
                for j in range(fade):
                    s[len(s) - fade + j] *= (fade - j) / fade
                made.append((s, 1))
        for i, (s, ch) in enumerate(made, 1):
            if name in SPOT_SPACE:
                if ch == 1:
                    s = [x for v in s for x in (v, v)]
                s, ch = in_space(ffmpeg, s + [0.0] * int(2 * RATE * SPACE[SPOT_SPACE[name]]['rt60']),
                                 SPOT_SPACE[name]), 2
            peak = max((abs(x) for x in s), default=0)
            if peak < 0.002:
                continue
            write(tmp, [x * 0.89 / peak for x in s], ch)
            p = os.path.join(d, '%02d.ogg' % i)
            encode(ffmpeg, tmp, p, '3')
            total += os.path.getsize(p)
        print('spot_%-9s %d' % (name, len(os.listdir(d))))
    os.remove(tmp)
    with open(os.path.join(out, 'CREDITS.txt'), 'w', encoding='utf-8', newline='\n') as f:
        f.write(CREDITS)
    print('%d kB in all' % (total // 1024))

if __name__ == '__main__':
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else shutil.which('ffmpeg') or 'ffmpeg',
         set(sys.argv[3:]))
