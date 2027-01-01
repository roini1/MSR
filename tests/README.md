# MSR headless smoke tests

After importing the project assets with Godot 4.3, run:

```sh
godot --headless --path . --script res://tests/world_smoke_test.gd
```

The test builds both `suramadu` and `sandbox` worlds and checks their main geometry, environment, and collision roots.

Sandbox uses four total traffic lanes (two in each direction) to support overtaking.

Lamp-name matching is intentionally specific to avoid treating unrelated rear-body or headrest meshes as lamps.
