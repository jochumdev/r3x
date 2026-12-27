{ den, lib, ... }:
{
  systems = lib.attrNames den.hosts;
}
