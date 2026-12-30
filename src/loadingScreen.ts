// Keep floor changes behind Isaac's loading animation, even when TRS text is hidden.
export class LoadingScreen {
  private sprite: Sprite | undefined;
  private nextFrame = 0;
  private readonly black = Color(0, 0, 0, 1);
  private readonly white = Color(1, 1, 1, 1);

  start(): void {
    if (this.sprite === undefined) {
      this.sprite = Sprite();
      this.sprite.Load("gfx/ui/loading.anm2", true);
    }
    if (this.sprite.IsLoaded()) {
      this.sprite.Play(this.sprite.GetDefaultAnimation(), true);
      this.nextFrame = 0;
    }
  }

  render(width: number, height: number, now: number): void {
    const { sprite } = this;
    if (sprite === undefined || !sprite.IsLoaded()) {
      return;
    }
    if (now >= this.nextFrame) {
      if (sprite.IsFinished(sprite.GetDefaultAnimation())) {
        sprite.Play(sprite.GetDefaultAnimation(), true);
      }
      sprite.Update();
      this.nextFrame = now + 1000 / 30;
    }
    // Fit the 480 by 270 animation by height and fill the sides on wide screens.
    const scale = height / 270;
    if (width > 480 * scale) {
      sprite.Color = this.black;
      sprite.Scale = Vector(width / 480, scale);
      sprite.Render(Vector(0, 0));
      sprite.Color = this.white;
    }
    sprite.Scale = Vector(scale, scale);
    sprite.Render(Vector((width - 480 * scale) / 2, 0));
  }
}
