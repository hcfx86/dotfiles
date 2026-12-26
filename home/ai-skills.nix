# The shared skill inventory under ai/skills: every directory that holds a SKILL.md
# is a skill, either directly or one category level down (the grouping Hermes
# uses). `name` is what Kiro keys on (~/.kiro/skills/<name>); `rel` is the path
# Hermes keeps (~/.hermes/skills/<rel>).
{ lib, root }:
let
  hasSkill = path: builtins.pathExists (path + "/SKILL.md");
  entries =
    name:
    let
      path = root + "/${name}";
    in
    if hasSkill path then
      [
        {
          inherit name;
          rel = name;
        }
      ]
    else
      lib.mapAttrsToList (skill: _: {
        name = skill;
        rel = "${name}/${skill}";
      }) (lib.filterAttrs (skill: _: hasSkill (path + "/${skill}")) (builtins.readDir path));
in
builtins.concatLists (
  lib.mapAttrsToList (name: _: entries name) (
    lib.filterAttrs (_: type: type == "directory") (builtins.readDir root)
  )
)
