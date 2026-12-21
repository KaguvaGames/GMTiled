// For the self-test of tiled_spawn.
in_create = variable_instance_exists(id, "hp") ? hp : undefined;
called = 0;
on_tiled_ready = function() { called++; };
