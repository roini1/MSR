# MSR headless smoke tests

After importing the project assets with Godot 4.3, run:

```sh
godot --headless --path . --script res://tests/world_smoke_test.gd
```

The test builds both `suramadu` and `sandbox` worlds and checks their main geometry, environment, and collision roots.
