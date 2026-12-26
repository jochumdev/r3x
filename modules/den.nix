{
  inputs,
  den,
  ...
}:
{
  imports = [
    inputs.den.flakeModule
    (inputs.den.namespace "r3x" true)
  ];

  config._module.args.__findFile = den.lib.__findFile;
}
