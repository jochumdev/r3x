{ r3x, ... }:
{
  # Minimal self-test host so the framework flake stays evaluable on its own,
  # without any project regions. Projects define their own hosts in their own
  # repos (see r3x-home/modules/hosts.nix for the regions/ based glue).
  den.hosts.x86_64-linux.live = {
    iso = true;
  };
  den.aspects.live = r3x.templates.live;
}
