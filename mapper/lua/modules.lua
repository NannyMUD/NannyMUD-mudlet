-- Ordered module list for the mapper client. Read by the XML bootstrap's elro.load_modules on
-- every load/mapreload, and by the offline harnesses. Order matters: geom and keys are preludes
-- others bind into locals; core owns elro.exits/elro.clk; tune owns elro.TUNE; canvas owns
-- elro.area_adjacency.
return {
  "border.lua",
  "geom.lua", "keys.lua", "game.lua", "core.lua", "pieces.lua", "automerge.lua", "tune.lua", "coords.lua", "canvas.lua", "inside.lua", "audit.lua", "topo.lua",
  "levers.lua", "eqw.lua", "eqlevers.lua", "grid.lua", "place.lua", "walk.lua", "render.lua", "flags.lua", "mapdraw.lua", "transitions.lua", "regions.lua", "floors.lua", "vert.lua",
  "special.lua", "generic.lua", "window.lua", "legend.lua", "export.lua", "view.lua", "overview.lua", "import.lua", "starter_map.lua", "starter.lua", "nanny_tutorial.lua", "changes.lua", "coinmaze.lua", "manual.lua", "xmlcore.lua", "mobs.lua", "descs.lua", "follow.lua", "doors.lua", "nanny_hints.lua", "help.lua", "leave.lua",
}
