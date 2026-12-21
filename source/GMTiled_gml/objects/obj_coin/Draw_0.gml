var turn = dsin(current_time * 0.2 + began * 57);
draw_sprite_ext(sprite_index, 0, x, y - 1.5 + 1.5 * dsin(current_time * 0.15 + began * 57), 0.35 + 0.65 * abs(turn), 1, 0, worth > 1 ? make_colour_rgb(255, 150, 130) : c_white, 1);
