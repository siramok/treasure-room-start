// Use one opaque frame as a solid black backdrop. Never play or advance the sprite.
export class LoadingScreen {
  private sprite: Sprite | undefined;
  private covered = false;

  start(): void {
    this.covered = false;
    if (this.sprite === undefined) {
      this.sprite = Sprite();
      this.sprite.Load("gfx/ui/loading.anm2", true);
      if (this.sprite.IsLoaded()) {
        this.sprite.SetFrame(this.sprite.GetDefaultAnimation(), 0);
        // Afterbirth+ requires explicit color offsets and render clamps.
        this.sprite.Color = Color(0, 0, 0, 1, 0, 0, 0);
      }
    }
  }

  render(width: number, height: number): void {
    const { sprite } = this;
    if (sprite === undefined || !sprite.IsLoaded()) {
      return;
    }
    sprite.Scale = Vector(width / 480, height / 270);
    const zero = Vector(0, 0);
    sprite.Render(zero, zero, zero);
    this.covered = true;
  }

  finish(): void {
    if (!this.covered) {
      return;
    }
    this.covered = false;
    // Let Isaac fade the room and HUD in together, without a loading icon.
    Game().Fadein(1 / 30, false);
  }
}
