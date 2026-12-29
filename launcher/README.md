# NannyMUD-UI

One package that installs the others: [ElrohirMapper](../mapper) and [NannyBasics](../basics).
A few seconds after it is installed it looks which of the two are missing, downloads them and
installs them. From then on each updates itself with `mapupdate` or `nanny update`.

It installs each package once. One you remove in Mudlet's Package Manager stays removed; to get it
back, install NannyMUD-UI again. If a download fails, it is tried again the next time you open the
profile. NannyMUD-UI itself can be removed once it has done its work.

The packages come from Mudlet's package repository when they are listed there, and from this
project's newest release until then.

## Building

`python launcher/build.py` runs the test and writes `NannyMUD-UI.mpackage`. The package has a version
of its own, in `config.lua`.
