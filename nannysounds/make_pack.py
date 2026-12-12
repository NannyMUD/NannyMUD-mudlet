"""Build game/<set>/NN.wav, the sounds for the game's own cues (see nannysounds.lua), from free
packs on OpenGameArt, unpacked under one folder (the folder names below are the archives' own):

  rpg_sound_pack            artisticdude, RPG Sound Pack                CC0
  150gameeffectsounds       untamedpixels, 150 Combat Sound Effects     CC0 (Kenney, lentikula)
  RPGsounds_Kenney          Kenney, 50 RPG sound effects                CC0
  fantasy_sfx_pack_vol_1    JC Sounds, Fantasy SFX Pack Vol 1           CC-BY 4.0
  fleshy_fight_sounds       will_leamon, Fleshy Fight Sounds            OGA-BY 3.0
  punch, sword_swing        DavidW, Punch SFX and Sword Swing           CC-BY 3.0 / OGA-BY 4.0
  qubodupImpact             qubodup, Impact                             CC0
  5Hit_Sounds               TinyWorlds, 5 Hit Sounds + Dying            CC0
  hits                      Independent.nu, 37 hits/punches             CC0
  sword_clash_-_starninjas_0  StarNinjas, 20 Sword Sound Effects        CC0
  medieval_sfx_weapon_on_weapon_1_of_2, _2_of_2
                            MedicineStorm, Medieval weapon impacts      CC0
  voices/<name>             the voice packs listed in CREDITS, each under its page's name

Each source is decoded by ffmpeg to mono at RATE, its leading silence cut and its peak evened
out; each sound in a set is then put together here: a swing, the blow landing at the swing's
peak, a wet layer on the heaviest, a slight random pitch, and for a flurry two or three blows.

  python nannysounds/make_pack.py <folder with the unpacked packs> [ffmpeg]
"""
import array
import glob
import math
import os
import random
import shutil
import subprocess
import sys
import wave

RATE = 32000
VARIANTS = 8
COMBAT_VARIANTS = 12  # the sets heard every round
COMBAT = {'%s_%s%s' % (f, t, x) for f in ('blade', 'blunt') for t in ('light', 'mid', 'heavy')
          for x in ('', '_flurry')} | {'miss', 'miss_flurry', 'bite', 'bite_heavy'}
PEAK = 0.89          # of full scale, every finished sound

JC = 'fantasy_sfx_pack_vol_1/Fantasy SFX Pack Vol 1/Single_Fantasy SFX Pack Vol 1_'
RPG = 'rpg_sound_pack/RPG Sound Pack/'
KEN = 'RPGsounds_Kenney/OGG/'
MELEE = '150gameeffectsounds/01_combat_melee/'
MAGIC = '150gameeffectsounds/04_magic_spells/'
FLESH = 'fleshy_fight_sounds/'
VO = 'voices/'

# the pools, as glob patterns under the root
POOLS = {
    'swing':      [JC + 'Sword_Swing_0*.wav', JC + 'Dagger_Swing_0*.wav', 'sword_swing/*.wav',
                   RPG + 'battle/swing*.wav'],
    'swing_big':  [JC + 'Heavy Sword_Swing_0*.wav'],
    'cut':        [FLESH + 'sword-1?.wav', FLESH + 'sword-arm-2?.wav', FLESH + 'piercing-*.wav',
                   KEN + 'knifeSlice*.ogg', KEN + 'chop.ogg'],
    'thud':       [FLESH + 'hammer-*.wav', FLESH + 'punch_*.wav', 'qubodupImpact/*/qubodupImpactMeat0*.flac',
                   '5Hit_Sounds/ogg/hit*.ogg', MELEE + 'impact_punch_*.wav', 'hits/*/hit*.flac',
                   'punch/punch_*.wav'],
    'clang':      [JC + 'Sword_Hit_Metal_0*.wav', JC + 'Dagger_Hit_Metal_0*.wav',
                   JC + 'Heavy Sword_Hit_Metal_0*.wav', 'sword_clash_-_starninjas_0/*.ogg'],
    'wet':        [RPG + 'NPC/slime/slime*.wav', 'qubodupImpact/*/qubodupImpactMeat0*.flac'],
    'bite':       [RPG + 'NPC/beetle/bite-small*.wav'],
    'fire':       [JC + 'Fireball Impact_0*.wav', MAGIC + 'Fire Spell Impact *.wav'],
    'cold':       [JC + 'Ice Shard  Projectile_Impact_0*.wav', MAGIC + 'Ice Spell Impact *.wav'],
    'electricity': [JC + 'Electric Spell_Hit_0*.wav', MAGIC + 'Lightning Spell Impact *.wav'],
    'magic':      [RPG + 'battle/magic1.wav', MAGIC + 'Wind Spell Impact *.wav', MAGIC + 'Earth Spell Impact *.wav'],
    'acid':       [RPG + 'inventory/bubble*.wav', RPG + 'NPC/slime/slime*.wav'],
    'drain':      [RPG + 'NPC/shade/shade*.wav'],
    # a kill as in a game for children: a soft fall and a magic puff, no scream
    'fall':       [MELEE + 'impact_punch_medium_*.wav', MELEE + 'SmallImpact_*.wav'],
    'poof':       [JC + 'Teleport_Out.wav', JC + 'Teleport_In.wav', MAGIC + 'Wind Spell Impact *.wav'],
    'clatter':    [RPG + 'inventory/metal-small*.wav', KEN + 'metalLatch.ogg', KEN + 'beltHandle*.ogg'],
    'unsheathe':  [RPG + 'battle/sword-unsheathe*.wav', KEN + 'drawKnife*.ogg'],
    'armour':     [RPG + 'inventory/chainmail*.wav', RPG + 'inventory/armor-light.wav', KEN + 'clothBelt*.ogg'],
    'cloth':      [RPG + 'inventory/cloth*.wav', KEN + 'cloth*.ogg', KEN + 'handleSmallLeather*.ogg'],
    'door':       [KEN + 'doorOpen_*.ogg', KEN + 'doorClose_*.ogg'],
    'break':      [RPG + 'inventory/metal-ringing.wav', KEN + 'metalPot*.ogg'],
    'burp':       [RPG + 'misc/burp.wav'],
    # eating, drinking and magic healing
    'gulp':       [RPG + 'inventory/bubble*.wav'],
    'mug':        [RPG + 'inventory/wood-small.wav'],
    'heal':       [MAGIC + 'Healing Spell Impact *.wav', JC + 'Healing Chime_0*.wav'],
    # voices: what each kind of fighter sounds like swinging, hurt and dying
    'male_effort':     [VO + 'effort-sounds-male-audio-pack/*_effort_grunt_male.wav',
                        VO + 'male-gruntyelling-sounds/*/*/3grunt*.wav'],
    'male_pain':       [VO + 'damage-sounds-male-audio-pack/*_damage_grunt_male.wav'],
    'guttural_grunt':  [RPG + 'NPC/ogre/ogre*.wav', RPG + 'NPC/giant/giant*.wav',
                        VO + 'monster-sound-effects-pack/*/*/monster-*.wav',
                        VO + '15-monster-gruntpaindeath-sounds/*/monster/grunt*.wav',
                        VO + '15-monster-gruntpaindeath-sounds/*/monster/pain*.wav'],
    'beast_grunt':     [VO + 'monster-sound-effects-2/*/*/monster-*.wav',
                        VO + 'monster-or-beast-sounds/*/*/Beast Growl*.wav',
                        VO + 'monster-or-beast-sounds/*/*/Yucky Beast*.wav',
                        VO + 'animal-or-beast-sounds/*/*/Voice*.wav', RPG + 'NPC/misc/wolfman.wav'],
    'spirit_grunt':    [RPG + 'NPC/shade/shade*.wav', VO + 'monster-or-beast-sounds/*/*/Spirit Shout.wav'],
}
# long takes of many strikes or grunts each, cut into single ones:
# name -> (patterns, kept from each take, longest in s)
MED = 'medieval_sfx_weapon_on_weapon_*/'
SLICED = {
    'clash':        ([MED + '* Blade on Blade.wav', MED + '* Blade on Hilt.wav', MED + '* Hilt on Blade.wav'], 6, 0.45),
    'clash_dull':   ([MED + '* Haft on *.wav', MED + '* Blade on haft.wav', MED + 'Mace *.wav'], 6, 0.45),
    'female_grunt': ([VO + 'female-gruntwork-1/FEMALE_Gruntwork_1.mp3'], 60, 0.8),
    'beast_snarl':  ([VO + 'monster-snarls/monster-snarl*[!0].ogg'], 8, 0.9),
}
MAXLEN = {'fire': 1.1, 'cold': 1.1, 'electricity': 1.1, 'magic': 1.0, 'drain': 0.9,
          'door': 1.0, 'break': 0.9, 'male_effort': 0.9, 'male_pain': 0.9, 'guttural_grunt': 0.8,
          'beast_grunt': 0.9, 'spirit_grunt': 0.9, 'fall': 0.5, 'poof': 1.4, 'gulp': 0.4,
          'mug': 0.4, 'heal': 2.2}
DEFAULT_MAX = 0.75

CREDITS = """The sounds under game/ for the game's own sound cues, put together by make_pack.py from:

  artisticdude, RPG Sound Pack (CC0): https://opengameart.org/content/rpg-sound-pack
  Kenney, 50 RPG sound effects and Impact Sounds (CC0): https://kenney.nl/assets
  lentikula, spell impacts (CC0): https://lentikula.itch.io
    (Kenney's impacts and lentikula's by way of untamedpixels' 150 Combat Sound Effects,
     https://opengameart.org/node/195932)
  JC Sounds, Fantasy SFX Pack Vol 1 (CC-BY 4.0):
    https://opengameart.org/content/jc-sounds-fantasy-sfx-pack-vol-1
  will_leamon, Fleshy Fight Sounds (OGA-BY 3.0): https://opengameart.org/content/fleshy-fight-sounds
  DavidW, Punch SFX (CC-BY 3.0) and Sword Swing (OGA-BY 4.0):
    https://opengameart.org/content/punch-sfx  https://opengameart.org/content/sword-swing
  qubodup, Impact (CC0): https://opengameart.org/content/impact
  TinyWorlds, 5 Hit Sounds + Dying (CC0): https://opengameart.org/content/5-hit-sounds-dying
  Independent.nu, 37 hits/punches (CC0): https://opengameart.org/node/2558
  Ben Jaszczak and Brian Nelson, put up by MedicineStorm, Medieval sound effects: Weapon impacts
    (CC0): https://opengameart.org/node/146863
  StarNinjas, 20 Sword Sound Effects (CC0): https://opengameart.org/node/122900

The voices under game/voice_*:

  VoiceBosch, EFFORT SOUNDS and DAMAGE SOUNDS (Male) (CC-BY-SA 4.0):
    https://opengameart.org/content/effort-sounds-male-audio-pack
    https://opengameart.org/content/damage-sounds-male-audio-pack
  PlumpDev, Female Gruntwork 1 (CC-BY-SA 4.0): https://opengameart.org/content/female-gruntwork-1
  HaelDB, Male Grunt/Yelling sounds (OGA-BY 3.0): https://opengameart.org/content/male-gruntyelling-sounds
  Michel Baradari, 15 monster grunt/pain/death sounds (CC-BY 3.0):
    https://opengameart.org/content/15-monster-gruntpaindeath-sounds
  Ogrebane, Monster Sound Effects Pack and Monster Sound Effects 2 (CC0):
    https://opengameart.org/content/monster-sound-effects-pack
    https://opengameart.org/content/monster-sound-effects-2
  pauliuw, Monster or beast sounds and Animal or beast sounds (CC0):
    https://opengameart.org/content/monster-or-beast-sounds
    https://opengameart.org/content/animal-or-beast-sounds
  Darsycho, Monster snarls (CC0): https://opengameart.org/content/monster-snarls

The voices made from the CC-BY-SA 4.0 sources (voice_male_effort, voice_male_pain,
voice_female_effort, voice_female_pain) are shared under CC-BY-SA 4.0 too.

The sounds here are changed from the originals: cut, mixed together, pitched and levelled.
"""

# ---- sources ----

def decode(ffmpeg, path, maxlen):
    """mono floats at RATE, leading silence cut, peak at 1"""
    af = 'silenceremove=start_periods=1:start_threshold=-45dB,atrim=0:%g' % maxlen
    raw = subprocess.run([ffmpeg, '-v', 'error', '-i', path, '-ac', '1', '-ar', str(RATE),
                          '-af', af, '-f', 's16le', '-'], capture_output=True, check=True).stdout
    s = array.array('h', raw)
    if sys.byteorder == 'big':
        s.byteswap()
    peak = max((abs(x) for x in s), default=0)
    if peak < 50:
        return None
    out = [x / peak for x in s]
    fade = min(len(out), int(0.04 * RATE))
    for i in range(fade):
        out[len(out) - fade + i] *= (fade - i) / fade
    return out

def strikes(ffmpeg, path, per_file, longest):
    """the single strikes in a long recording of many: each onset (a 10 ms frame far louder than
    the 80 ms before it) to the next, at most `longest` seconds, peak at 1"""
    raw = subprocess.run([ffmpeg, '-v', 'error', '-i', path, '-ac', '1', '-ar', str(RATE),
                          '-f', 's16le', '-'], capture_output=True, check=True).stdout
    s = array.array('h', raw)
    if sys.byteorder == 'big':
        s.byteswap()
    fr = RATE // 100
    rms = [math.sqrt(sum(x * x for x in s[i:i + fr]) / fr) for i in range(0, len(s) - fr, fr)]
    top = max(rms, default=0)
    onsets, last = [], -100
    for i in range(8, len(rms)):
        floor = sum(rms[i - 8:i]) / 8
        if rms[i] > 0.12 * top and rms[i] > 3.5 * floor + 1 and i - last >= 25:
            onsets.append(i)
            last = i
    out = []
    for k, o in enumerate(onsets):
        a = max(0, o * fr - fr // 3)
        end = onsets[k + 1] * fr - fr // 2 if k + 1 < len(onsets) else len(s)
        b = min(end, a + int(longest * RATE))
        if b - a < int(0.12 * RATE):
            continue
        piece = s[a:b]
        peak = max(abs(x) for x in piece) or 1
        seg = [x / peak for x in piece]
        fade = min(len(seg), int(0.06 * RATE))
        for i in range(fade):
            seg[len(seg) - fade + i] *= (fade - i) / fade
        out.append(seg)
    if len(out) > per_file:
        step = len(out) / per_file
        out = [out[int(i * step)] for i in range(per_file)]
    return out

def load_pools(root, ffmpeg):
    pools = {}
    for name, (pats, per_file, longest) in SLICED.items():
        pools[name] = []
        for p in pats:
            hits = sorted(glob.glob(os.path.join(root, p)))
            if not hits:
                sys.exit('nothing matches %s' % p)
            for f in hits:
                pools[name] += strikes(ffmpeg, f, per_file, longest)
        print('%-12s %d strikes' % (name, len(pools[name])))
    for name, pats in POOLS.items():
        maxlen = MAXLEN.get(name, DEFAULT_MAX)
        files = []
        for p in pats:
            hits = sorted(glob.glob(os.path.join(root, p)))
            if not hits:
                sys.exit('nothing matches %s' % p)
            files += hits
        pools[name] = [s for s in (decode(ffmpeg, f, maxlen)
                                   for f in files) if s]
        print('%-12s %d sources' % (name, len(pools[name])))
    # the short metal hits join the strikes cut from the long takes
    pools['clash'] += pools.pop('clang')
    return pools

# ---- putting a sound together ----

def pitch(s, r):
    """resampled by r: above 1 higher and shorter"""
    n = int(len(s) / r)
    out = [0.0] * n
    for i in range(n):
        x = i * r
        j = int(x)
        f = x - j
        a = s[j] if j < len(s) else 0.0
        b = s[j + 1] if j + 1 < len(s) else 0.0
        out[i] = a + (b - a) * f
    return out

def peak_at(s):
    """where a sound is loudest, in samples"""
    best, at = 0, 0
    for i in range(0, len(s), 32):
        v = abs(s[i])
        if v > best:
            best, at = v, i
    return at

def mix(layers):
    """layers of (samples, start in samples, gain) into one, peak at PEAK"""
    n = max(start + len(s) for s, start, _ in layers)
    out = [0.0] * n
    for s, start, g in layers:
        for i, v in enumerate(s):
            out[start + i] += v * g
    peak = max(abs(v) for v in out) or 1
    return [v / peak * PEAK for v in out]

class Maker:
    def __init__(self, pools, seed):
        self.pools, self.rnd = pools, random.Random(seed)
        self.bags = {}

    def take(self, pool):
        """the next source of a pool, each used once before any is used again"""
        bag = self.bags.get(pool)
        if not bag:
            bag = list(range(len(self.pools[pool])))
            self.rnd.shuffle(bag)
            self.bags[pool] = bag
        return self.pools[pool][bag.pop()]

    def p(self, s, lo=0.92, hi=1.08):
        return pitch(s, self.rnd.uniform(lo, hi))

    def blow(self, land, weight, swing='swing'):
        """one blow as layers from 0: a swing, then `land` at its peak; weight 0 light .. 2 heavy"""
        low = (1.0, 1.12) if weight == 0 else (0.94, 1.06) if weight == 1 else (0.84, 0.96)
        sw = self.p(self.take('swing_big' if weight == 2 and swing == 'swing' else swing), *low)
        # a blow as often meets armour as flesh: steel on a blade's, a dull knock on a club's
        pool = land
        if land == 'cut' and self.rnd.random() < 0.45:
            pool = 'clash'
        elif land == 'thud' and self.rnd.random() < 0.3:
            pool = 'clash_dull'
        hit = self.p(self.take(pool), *low)
        at = max(0, peak_at(sw) - int(0.01 * RATE))
        layers = [(sw, 0, 0.45 if weight else 0.35),
                  (hit, at, (0.55, 0.8, 1.0)[weight] * (0.7 if pool.startswith('clash') else 1))]
        if weight == 2 and pool in ('cut', 'bite') and self.rnd.random() < 0.35:
            layers.append((self.p(self.take('wet')), at + int(0.03 * RATE), 0.3))
        if weight == 2 and pool == 'thud':
            layers.append((self.p(self.take('thud'), 0.7, 0.8), at, 0.6))
        return layers

    def flurry(self, land, weight, n):
        layers, t = [], 0
        for _ in range(n):
            for s, start, g in self.blow(land, weight):
                layers.append((s, start + t, g))
            t += int(self.rnd.uniform(0.15, 0.24) * RATE)
        return mix(layers)

    def miss(self, n=1):
        layers, t = [], 0
        for _ in range(n):
            # a clean whoosh, a parry or a block
            sw = self.p(self.take('swing'), 0.9, 1.12)
            layers.append((sw, t, 1.0))
            r = self.rnd.random()
            if r < 0.35:
                layers.append((self.p(self.take('clash')), peak_at(sw) + t, 0.55))
            elif r < 0.55:
                layers.append((self.p(self.take('clash_dull')), peak_at(sw) + t, 0.5))
            t += int(self.rnd.uniform(0.16, 0.26) * RATE)
        return mix(layers)

    def plain(self, pool, lo=0.94, hi=1.06):
        return mix([(self.p(self.take(pool), lo, hi), 0, 1.0)])

    def death(self, voice=None):
        """an "oof" in the voice given, a soft fall, and a puff as the body vanishes"""
        layers, t = [], 0
        if voice:
            v = self.p(self.take(voice), 0.98, 1.08)
            layers.append((v, 0, 0.8))
            t = min(len(v), int(0.3 * RATE))
        layers.append((self.p(self.take('fall'), 0.85, 0.95), t, 0.45))
        layers.append((self.p(self.take('poof'), 0.95, 1.1), t + int(0.08 * RATE), 0.5))
        return mix(layers)

    def eat(self):
        """two or three soft crunching bites"""
        layers, t = [], 0
        for k in range(self.rnd.choice((2, 3))):
            layers.append((self.p(self.take('bite'), 0.72, 0.88), t, 1.0 - 0.2 * k))
            t += int(self.rnd.uniform(0.26, 0.36) * RATE)
        return mix(layers)

    def glunk(self):
        """the throat's part of a swallow: a short low tone falling in pitch"""
        n, ph, out = int(0.13 * RATE), 0.0, []
        f0, f1 = self.rnd.uniform(230, 290), self.rnd.uniform(130, 160)
        for i in range(n):
            t = i / RATE
            ph += 2 * math.pi * (f1 + (f0 - f1) * math.exp(-t / 0.04)) / RATE
            out.append(math.sin(ph) * min(1.0, t / 0.005) * math.exp(-t / 0.035))
        return out

    def gulps(self, n):
        layers, t = [], 0
        for _ in range(n):
            layers.append((self.p(self.take('gulp'), 0.5, 0.65), t, 0.55))
            layers.append((self.glunk(), t, 0.7))
            t += int(self.rnd.uniform(0.34, 0.44) * RATE)
        return layers, t

    def exhale(self):
        """a soft, satisfied breath out"""
        n, y, out = int(0.55 * RATE), 0.0, []
        for i in range(n):
            t = i / RATE
            y += 0.08 * (self.rnd.gauss(0, 1) - y)
            out.append(y * min(1.0, t / 0.08) * math.exp(-max(0.0, t - 0.08) / 0.15))
        peak = max(abs(v) for v in out) or 1
        return [v / peak for v in out]

    def drink(self):
        """a soft drink: two or three gulps and a breath out"""
        layers, t = self.gulps(self.rnd.choice((2, 3)))
        layers.append((self.exhale(), t, 0.3))
        return mix(layers)

    def booze(self):
        """something strong: gulps, the mug set down, and now and then a burp"""
        layers, t = self.gulps(self.rnd.choice((2, 3)))
        layers.append((self.p(self.take('mug'), 0.85, 1.0), t, 0.6))
        if self.rnd.random() < 0.4:
            layers.append((self.p(self.take('burp'), 0.95, 1.2), t + int(0.45 * RATE), 0.45))
        return mix(layers)

def sets(m):
    """set name -> a function making one sound of it"""
    s = {}
    for land, fam in (('cut', 'blade'), ('thud', 'blunt')):
        for w, tier in enumerate(('light', 'mid', 'heavy')):
            s['%s_%s' % (fam, tier)] = (lambda land=land, w=w: mix(m.blow(land, w)))
            s['%s_%s_flurry' % (fam, tier)] = (lambda land=land, w=w: m.flurry(land, w, m.rnd.choice((2, 3))))
    s['bite'] = lambda: mix(m.blow('bite', 1, 'swing'))
    s['bite_heavy'] = lambda: mix(m.blow('bite', 2, 'swing'))
    s['miss'] = lambda: m.miss(1)
    s['miss_flurry'] = lambda: m.miss(m.rnd.choice((2, 3)))
    for pool in ('fire', 'cold', 'electricity', 'magic', 'acid', 'drain', 'door', 'break'):
        s[pool] = (lambda pool=pool: m.plain(pool))
    s['die'] = lambda: m.death()
    s['unwield'] = lambda: m.plain('clatter')
    s['wield'] = lambda: m.plain('unsheathe')
    s['wear'] = lambda: m.plain('armour')
    s['remove'] = lambda: m.plain('cloth')
    s['soul_burp'] = lambda: m.plain('burp', 0.9, 1.1)
    # voices: voice_<kind of fighter>_<effort|pain|death>; a voice is only nudged in pitch
    for who, grunt in (('male', None), ('female', 'female_grunt'), ('guttural', 'guttural_grunt'),
                       ('beast', 'beast_grunt'), ('spirit', 'spirit_grunt')):
        effort = 'male_effort' if who == 'male' else grunt
        pain = 'male_pain' if who == 'male' else grunt
        s['voice_%s_effort' % who] = (lambda p=effort: m.plain(p, 0.96, 1.04))
        s['voice_%s_pain' % who] = (lambda p=pain: m.plain(p, 0.96, 1.04))
        s['voice_%s_death' % who] = (lambda p=pain: m.death(p))
    s['voice_beast_effort'] = lambda: m.plain(m.rnd.choice(('beast_grunt', 'beast_snarl')), 0.94, 1.06)
    # last, so the sets before them come out as they did
    s['eat'] = m.eat
    s['drink'] = m.drink
    s['drink_alcohol'] = m.booze
    s['heal_magic'] = lambda: m.plain('heal', 0.97, 1.03)
    return s

# how many of each voice: the commonest get the most
VOICE_VARIANTS = {'voice_male_effort': 16, 'voice_male_pain': 12, 'voice_female_effort': 12,
                  'voice_female_pain': 12}

def write(path, samples):
    s = array.array('h', (max(-32767, min(32767, int(v * 32767))) for v in samples))
    if sys.byteorder == 'big':
        s.byteswap()
    with wave.open(path, 'wb') as o:
        o.setnchannels(1)
        o.setsampwidth(2)
        o.setframerate(RATE)
        o.writeframes(s.tobytes())

# ---- rooms: every sound also comes out as heard in a cave and indoors ----

# rt60: s for the tail to die away by 60 dB; early: (ms, gain) of the first echoes; dark: a
# one-pole low-pass on the tail, lower is darker; wet: the tail's share against the dry sound
SPACES = {
    'cave': {'rt60': 2.3, 'pre': 0.025, 'early': ((45, 0.55), (90, 0.4), (150, 0.3), (240, 0.22)),
             'dark': 0.22, 'wet': 0.6},
    'hall': {'rt60': 0.65, 'pre': 0.006, 'early': ((11, 0.5), (19, 0.4), (31, 0.3), (47, 0.2)),
             'dark': 0.55, 'wet': 0.32},
    # outdoors: the ground close by and little else
    'open': {'rt60': 0.35, 'pre': 0.004, 'early': ((6, 0.35), (35, 0.12)), 'dark': 0.4, 'wet': 0.12},
    # trees all round: many small reflections, soon gone
    'forest': {'rt60': 0.9, 'pre': 0.01, 'early': ((18, 0.2), (33, 0.18), (52, 0.15), (80, 0.12), (120, 0.08)),
               'dark': 0.3, 'wet': 0.22},
    # between house walls: a slap back from across the street
    'street': {'rt60': 0.7, 'pre': 0.005, 'early': ((9, 0.3), (70, 0.35), (140, 0.2), (210, 0.1)),
               'dark': 0.45, 'wet': 0.25},
    # among rocks: the echo off a far face
    'heights': {'rt60': 1.2, 'pre': 0.01, 'early': ((8, 0.25), (380, 0.35), (760, 0.15)),
                'dark': 0.25, 'wet': 0.3},
}
QUALITY = '4'        # libvorbis -q:a

def impulse(sp, rnd):
    """a made-up room: a few early echoes, then decaying, filtered noise"""
    n = int((sp['pre'] + sp['rt60']) * RATE)
    out, y = [0.0] * n, 0.0
    start = int(sp['pre'] * RATE)
    for i in range(start, n):
        t = (i - start) / RATE
        y += sp['dark'] * (rnd.gauss(0, 1) - y)
        out[i] = y * math.exp(-6.91 * t / sp['rt60']) * 0.5
    for ms, g in sp['early']:
        out[int(ms / 1000 * RATE)] += g
    out[0] = 0.0
    return out

def encode(ffmpeg, src, dst, space=None, ir=None, length=0.0):
    """src wav -> dst ogg, through the room's impulse when a space is given"""
    cmd = [ffmpeg, '-v', 'error', '-y', '-i', src]
    if space:
        sp = SPACES[space]
        tail = min(sp['rt60'], 1.6)
        total = length + tail
        cmd += ['-i', ir, '-filter_complex',
                '[0]apad=pad_dur=%g,asplit[d][x];[x][1]afir=dry=1:wet=1[w];'
                '[d][w]amix=inputs=2:weights=1 %g:normalize=0,atrim=0:%g,'
                'afade=t=out:st=%g:d=%g,alimiter=limit=0.9[o]'
                % (tail, sp['wet'], total, max(0, total - 0.4), 0.4), '-map', '[o]']
    cmd += ['-ac', '1', '-ar', str(RATE), '-c:a', 'libvorbis', '-q:a', QUALITY, dst]
    subprocess.run(cmd, check=True)

def main(root, ffmpeg):
    pools = load_pools(root, ffmpeg)
    m = Maker(pools, 1729)
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, 'game')
    # game/amb is make_ambience.py's
    for old in glob.glob(os.path.join(out, '*')):
        if os.path.basename(old) != 'amb':
            shutil.rmtree(old) if os.path.isdir(old) else os.remove(old)
    tmp = os.path.join(here, '_tmp')
    os.makedirs(tmp, exist_ok=True)
    irs = {}
    for space, sp in SPACES.items():
        irs[space] = os.path.join(tmp, 'ir_%s.wav' % space)
        write(irs[space], impulse(sp, random.Random(space)))
    total = 0
    for name, make in sets(m).items():
        n = 1 if name == 'soul_burp' else VOICE_VARIANTS.get(name) or (COMBAT_VARIANTS if name in COMBAT else VARIANTS)
        for d in [name] + ['%s/%s' % (sp, name) for sp in SPACES]:
            os.makedirs(os.path.join(out, d))
        lens = []
        for i in range(1, n + 1):
            snd = make()
            dry = os.path.join(tmp, 'dry.wav')
            write(dry, snd)
            lens.append(len(snd) / RATE)
            p = os.path.join(out, name, '%02d.ogg' % i)
            encode(ffmpeg, dry, p)
            total += os.path.getsize(p)
            for space in SPACES:
                p = os.path.join(out, space, name, '%02d.ogg' % i)
                encode(ffmpeg, dry, p, space, irs[space], len(snd) / RATE)
                total += os.path.getsize(p)
        print('%-20s %d, %.2f..%.2f s' % (name, n, min(lens), max(lens)))
    shutil.rmtree(tmp)
    with open(os.path.join(out, 'CREDITS.txt'), 'w', encoding='utf-8', newline='\n') as f:
        f.write(CREDITS)
    print('%d kB in all' % (total // 1024))

if __name__ == '__main__':
    if len(sys.argv) not in (2, 3):
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2] if len(sys.argv) == 3 else shutil.which('ffmpeg') or 'ffmpeg')
