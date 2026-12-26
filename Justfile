# r3x framework repo — project operations (build/switch/deploy/secrets) live
# in the consuming project repos, e.g. r3x-home.

fmt *args:
    nix fmt -- {{ args }}

help:
    just -l
