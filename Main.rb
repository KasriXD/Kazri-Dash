require 'ruby2d'

set width: 1080, height: 720, title: "GD Infinite"

@bg_rect = Rectangle.new(x: 0, y: 0, width: 1080, height: 720, color: [0.08, 0.08, 0.22, 1], z: 0)

GROUND_Y = 620
PLAYER_SIZE = 50
GRAVITY = 0.7
JUMP_POWER = -17
GAME_SPEED_BASE = 7
OBSTACLE_SPAWN_X = 1150

@state = :menu

@record = 0
@score = 0
@last_score = 0
@score_timer = 0

@player_x = 200
@player_y = GROUND_Y.to_f
@vel_y = 0.0
@on_ground = true
@rotation = 0.0

@mode = :cube
@ship_flap = false
@wave_dir = 1

@obstacles = []
@spawn_timer = 0
@spawn_interval = 90
@game_speed = GAME_SPEED_BASE.to_f

@bg_squares = []
@bg_scroll = 0.0

@platforms = []

@floor_tiles = []
@ceiling_tiles = []

@mode_timer = 0
@mode_duration = 600
@next_mode = :cube
@mode_transition_queued = false

@portal_objects = []

@cube_segment_count = 0

def floor_y_for_mode(mode)
  mode == :wave ? GROUND_Y + 10 : GROUND_Y
end

def build_background
  @bg_squares.each(&:remove)
  @bg_squares = []
  15.times do |i|
    s = Square.new(
      x: i * 80, y: rand(100..500),
      size: rand(20..50),
      color: [0.15, 0.15 + rand * 0.1, 0.35 + rand * 0.1, 0.4]
    )
    @bg_squares << s
  end
end

def build_floor_and_ceiling
  @floor_tiles.each(&:remove)
  @floor_tiles = []
  @ceiling_tiles.each(&:remove)
  @ceiling_tiles = []

  cols = (Window.width / 70) + 3
  cols.times do |i|
    ft = Square.new(x: i * 70, y: GROUND_Y + PLAYER_SIZE, size: 70, color: [0.2, 0.2, 0.2, 1])
    @floor_tiles << ft
    ct = Square.new(x: i * 70, y: -10, size: 20, color: [0.2, 0.2, 0.2, 0.0])
    @ceiling_tiles << ct
  end
end

def show_ceiling(visible)
  @ceiling_tiles.each { |t| t.color = visible ? [0.2, 0.2, 0.2, 1] : [0, 0, 0, 0] }
end

def reset_obstacles
  @obstacles.each { |o| o[:shape].remove }
  @obstacles = []
  @platforms.each { |p| p[:shape].remove }
  @platforms = []
  @portal_objects.each { |p| p[:shape].remove }
  @portal_objects = []
end

def reset_player
  @player_y = GROUND_Y.to_f
  @vel_y = 0.0
  @on_ground = true
  @rotation = 0.0
  @mode = :cube
  @wave_dir = 1
  @ship_flap = false
end

def reset_game
  reset_obstacles
  reset_player
  @score = 0
  @score_timer = 0
  @spawn_timer = 0
  @spawn_interval = 90
  @game_speed = GAME_SPEED_BASE.to_f
  @mode_timer = 0
  @cube_segment_count = 0
  @mode_transition_queued = false
  @next_mode = :cube
  show_ceiling(false)
end

@player_shape = Square.new(x: @player_x, y: @player_y, size: PLAYER_SIZE, color: 'blue', z: 5)

@ui_score_text = Text.new("", x: 20, y: 15, size: 28, color: 'white', z: 10)
@ui_mode_text  = Text.new("", x: 20, y: 50, size: 18, color: [1, 1, 0.3, 0.9], z: 10)

@menu_bg      = Rectangle.new(x: 0, y: 0, width: 1080, height: 720, color: [0.05, 0.05, 0.15, 1], z: 20)
@menu_title   = Text.new("GEOMETRY DASH", x: 220, y: 180, size: 72, color: 'yellow', z: 21)
@menu_sub     = Text.new("infinite runner", x: 420, y: 280, size: 28, color: [0.7, 0.7, 1, 1], z: 21)
@menu_btn     = Rectangle.new(x: 390, y: 370, width: 300, height: 70, color: [0.2, 0.7, 0.2, 1], z: 21)
@menu_btn_txt = Text.new("PLAY", x: 485, y: 385, size: 40, color: 'white', z: 22)
@menu_record  = Text.new("Record: 0", x: 430, y: 470, size: 28, color: [0.8, 0.8, 1, 1], z: 21)

@death_bg      = Rectangle.new(x: 200, y: 200, width: 680, height: 320, color: [0.05, 0.05, 0.15, 0.95], z: 20)
@death_title   = Text.new("YOU DIED", x: 390, y: 220, size: 56, color: 'red', z: 21)
@death_score   = Text.new("", x: 340, y: 305, size: 30, color: 'white', z: 21)
@death_record  = Text.new("", x: 340, y: 350, size: 26, color: [0.8, 0.8, 1, 1], z: 21)
@death_btn     = Rectangle.new(x: 390, y: 400, width: 300, height: 65, color: [0.2, 0.7, 0.2, 1], z: 21)
@death_btn_txt = Text.new("RETRY", x: 475, y: 415, size: 38, color: 'white', z: 22)

def show_menu_ui(visible)
  [@menu_bg, @menu_title, @menu_sub, @menu_btn, @menu_btn_txt, @menu_record].each do |e|
    e.color = visible ? e.color.tap { |c| c.a = (e == @menu_bg ? 1.0 : 1.0) } : Color.new([0,0,0,0])
  end
  if visible
    @menu_bg.color      = [0.05, 0.05, 0.15, 1]
    @menu_title.color   = 'yellow'
    @menu_sub.color     = [0.7, 0.7, 1, 1]
    @menu_btn.color     = [0.2, 0.7, 0.2, 1]
    @menu_btn_txt.color = 'white'
    @menu_record.color  = [0.8, 0.8, 1, 1]
    @menu_record.text   = "Record: #{@record}"
  else
    [@menu_bg, @menu_title, @menu_sub, @menu_btn, @menu_btn_txt, @menu_record].each { |e| e.color = [0,0,0,0] }
  end
end

def show_death_ui(visible)
  if visible
    @death_bg.color      = [0.05, 0.05, 0.15, 0.95]
    @death_title.color   = 'red'
    @death_score.color   = 'white'
    @death_record.color  = [0.8, 0.8, 1, 1]
    @death_btn.color     = [0.2, 0.7, 0.2, 1]
    @death_btn_txt.color = 'white'
    @death_score.text    = "Score: #{@last_score}"
    @death_record.text   = "Record: #{@record}"
  else
    [@death_bg, @death_title, @death_score, @death_record, @death_btn, @death_btn_txt].each { |e| e.color = [0,0,0,0] }
  end
end

build_background
build_floor_and_ceiling
show_menu_ui(true)
show_death_ui(false)

def spawn_obstacle
  pattern = rand(10)

  if @mode == :cube
    if pattern < 3
      h = [70, 105, 140][rand(3)]
      s = Square.new(x: OBSTACLE_SPAWN_X, y: GROUND_Y + PLAYER_SIZE - h, size: h == 70 ? 70 : h == 105 ? 70 : 70, color: [0.9, 0.2, 0.2, 1], z: 4)
      s2 = pattern == 2 ? Square.new(x: OBSTACLE_SPAWN_X, y: GROUND_Y + PLAYER_SIZE - h - 72, size: 70, color: [0.85, 0.15, 0.15, 1], z: 4) : nil
      @obstacles << { shape: s, type: :spike }
      @obstacles << { shape: s2, type: :spike } if s2
    elsif pattern < 5
      plat = Square.new(x: OBSTACLE_SPAWN_X, y: GROUND_Y - 110, size: 70, color: [0.3, 0.6, 0.9, 1], z: 4)
      @platforms << { shape: plat }
      spike = Square.new(x: OBSTACLE_SPAWN_X + 72, y: GROUND_Y + PLAYER_SIZE - 70, size: 70, color: [0.9, 0.2, 0.2, 1], z: 4)
      @obstacles << { shape: spike, type: :spike }
    elsif pattern < 7
      spike = Square.new(x: OBSTACLE_SPAWN_X, y: GROUND_Y + PLAYER_SIZE - 70, size: 70, color: [0.9, 0.2, 0.2, 1], z: 4)
      @obstacles << { shape: spike, type: :spike }
      spike2 = Square.new(x: OBSTACLE_SPAWN_X + 120, y: GROUND_Y + PLAYER_SIZE - 70, size: 70, color: [0.9, 0.2, 0.2, 1], z: 4)
      @obstacles << { shape: spike2, type: :spike }
    else
      spike = Square.new(x: OBSTACLE_SPAWN_X, y: GROUND_Y + PLAYER_SIZE - 70, size: 70, color: [0.9, 0.2, 0.2, 1], z: 4)
      @obstacles << { shape: spike, type: :spike }
    end

    if @score > 200 && !@mode_transition_queued
      portal_modes = [:ship, :wave]
      if rand(100) < 30
        @next_mode = portal_modes.sample
        @mode_transition_queued = true
        col = @next_mode == :ship ? [0.2, 1, 0.5, 1] : [1, 0.5, 0.1, 1]
        portal = Square.new(x: OBSTACLE_SPAWN_X + 200, y: GROUND_Y - 160, size: 40, color: col, z: 4)
        @portal_objects << { shape: portal, mode: @next_mode }
      end
    end

  elsif @mode == :ship
    if pattern < 5
      ceiling_block = Square.new(x: OBSTACLE_SPAWN_X, y: rand(80..200), size: 70, color: [0.9, 0.2, 0.2, 1], z: 4)
      @obstacles << { shape: ceiling_block, type: :spike }
    else
      floor_block = Square.new(x: OBSTACLE_SPAWN_X, y: GROUND_Y - 60, size: 70, color: [0.9, 0.2, 0.2, 1], z: 4)
      @obstacles << { shape: floor_block, type: :spike }
      ceiling_block = Square.new(x: OBSTACLE_SPAWN_X, y: rand(80..200), size: 70, color: [0.9, 0.2, 0.2, 1], z: 4)
      @obstacles << { shape: ceiling_block, type: :spike }
    end

    if rand(100) < 20 && !@mode_transition_queued
      @next_mode = :cube
      @mode_transition_queued = true
      portal = Square.new(x: OBSTACLE_SPAWN_X + 150, y: GROUND_Y - 160, size: 40, color: [0.4, 0.6, 1, 1], z: 4)
      @portal_objects << { shape: portal, mode: :cube }
    end

  elsif @mode == :wave
    if pattern < 4
      bar = Square.new(x: OBSTACLE_SPAWN_X, y: rand(150..GROUND_Y - 80), size: 50, color: [0.9, 0.2, 0.2, 1], z: 4)
      @obstacles << { shape: bar, type: :spike }
    else
      bar1 = Square.new(x: OBSTACLE_SPAWN_X, y: rand(100..250), size: 50, color: [0.9, 0.2, 0.2, 1], z: 4)
      bar2 = Square.new(x: OBSTACLE_SPAWN_X, y: rand(350..GROUND_Y - 60), size: 50, color: [0.9, 0.2, 0.2, 1], z: 4)
      @obstacles << { shape: bar1, type: :spike }
      @obstacles << { shape: bar2, type: :spike }
    end

    if rand(100) < 20 && !@mode_transition_queued
      @next_mode = :cube
      @mode_transition_queued = true
      portal = Square.new(x: OBSTACLE_SPAWN_X + 150, y: GROUND_Y - 160, size: 40, color: [0.4, 0.6, 1, 1], z: 4)
      @portal_objects << { shape: portal, mode: :cube }
    end
  end
end

def boxes_collide?(ax, ay, aw, ah, bx, by, bw, bh)
  ax < bx + bw && ax + aw > bx && ay < by + bh && ay + ah > by
end

def player_on_platform?
  PLAYER_SIZE.tap do
    @platforms.each do |p|
      px = p[:shape].x
      py = p[:shape].y
      ps = p[:shape].size
      if @player_x + PLAYER_SIZE > px + 4 &&
         @player_x < px + ps - 4 &&
         @player_y + PLAYER_SIZE >= py &&
         @player_y + PLAYER_SIZE <= py + 12 &&
         @vel_y >= 0
        return py
      end
    end
  end
  nil
end

def apply_cube_physics
  @vel_y += GRAVITY
  @player_y += @vel_y

  plat_top = player_on_platform?
  if plat_top
    @player_y = plat_top - PLAYER_SIZE
    @vel_y = 0
    @on_ground = true
  end

  if @player_y >= GROUND_Y
    @player_y = GROUND_Y.to_f
    @vel_y = 0
    @on_ground = true
  end

  if @player_y < 0
    @player_y = 0
    @vel_y = 0
  end

  @rotation += 6 unless @on_ground
end

def apply_ship_physics
  gravity_dir = 1
  gravity_dir = -1 if @ship_flap
  @vel_y += GRAVITY * gravity_dir * 0.5
  @vel_y = @vel_y.clamp(-12, 12)
  @player_y += @vel_y

  if @player_y >= GROUND_Y
    @player_y = GROUND_Y.to_f
    @vel_y = 0
  end

  if @player_y < 10
    @player_y = 10
    @vel_y = 0
  end
end

def apply_wave_physics
  speed = 6
  @player_y += speed * @wave_dir
  if @player_y >= GROUND_Y
    @player_y = GROUND_Y.to_f
    @wave_dir = -1
  end
  if @player_y <= 10
    @player_y = 10.0
    @wave_dir = 1
  end
end

def update_background
  @bg_scroll -= @game_speed * 0.3
  @bg_squares.each_with_index do |sq, i|
    sq.x = ((sq.x - @game_speed * 0.3) % 1200) - 50
  end

  @floor_tiles.each do |ft|
    ft.x -= @game_speed
    ft.x += Window.width + 70 if ft.x < -70
  end
end

def update_obstacles_and_platforms
  @obstacles.each do |obs|
    obs[:shape].x -= @game_speed
  end
  @platforms.each do |p|
    p[:shape].x -= @game_speed
  end
  @portal_objects.each do |po|
    po[:shape].x -= @game_speed
  end

  @obstacles.reject! do |obs|
    if obs[:shape].x < -100
      obs[:shape].remove
      true
    else
      false
    end
  end
  @platforms.reject! do |p|
    if p[:shape].x < -100
      p[:shape].remove
      true
    else
      false
    end
  end
  @portal_objects.reject! do |po|
    if po[:shape].x < -100
      po[:shape].remove
      true
    else
      false
    end
  end
end

def check_portal_collisions
  @portal_objects.each do |po|
    sx = po[:shape].x; sy = po[:shape].y; ss = po[:shape].size
    if boxes_collide?(@player_x, @player_y, PLAYER_SIZE, PLAYER_SIZE, sx, sy, ss, ss)
      switch_mode(po[:mode])
      po[:shape].remove
      @portal_objects.delete(po)
      @mode_transition_queued = false
      break
    end
  end
end

def switch_mode(new_mode)
  @mode = new_mode
  @vel_y = 0
  @wave_dir = 1
  @ship_flap = false
  @on_ground = true
  if new_mode == :ship
    show_ceiling(true)
    @ceiling_tiles.each { |ct| ct.y = 0 }
  else
    show_ceiling(false)
  end
  color = case new_mode
    when :cube then 'blue'
    when :ship then [0.2, 1.0, 0.5, 1]
    when :wave then [1.0, 0.5, 0.1, 1]
  end
  @player_shape.color = color
end

def check_death_collisions
  @obstacles.each do |obs|
    sx = obs[:shape].x; sy = obs[:shape].y; ss = obs[:shape].size
    pad = 6
    if boxes_collide?(
      @player_x + pad, @player_y + pad,
      PLAYER_SIZE - pad * 2, PLAYER_SIZE - pad * 2,
      sx, sy, ss, ss
    )
      trigger_death
      return
    end
  end

  if @mode == :ship
    if @player_y <= 12 || @player_y + PLAYER_SIZE >= GROUND_Y + PLAYER_SIZE - 5
      trigger_death
    end
  end
end

def trigger_death
  @last_score = @score
  @record = @score if @score > @record
  @state = :dead
  show_death_ui(true)
  @ui_score_text.text = ""
  @ui_mode_text.text = ""
end

def update_score
  @score_timer += 1
  if @score_timer >= 6
    @score += 1
    @score_timer = 0
  end
  @game_speed = GAME_SPEED_BASE + (@score / 80.0).clamp(0, 6)
  @spawn_interval = [90 - (@score / 10), 38].max
end

def mode_display_name
  case @mode
  when :cube then "CUBE"
  when :ship then "SHIP"
  when :wave then "WAVE"
  end
end

def bg_color_for_mode
  case @mode
  when :cube then [0.08, 0.08, 0.22, 1]
  when :ship then [0.04, 0.16, 0.10, 1]
  when :wave then [0.18, 0.08, 0.04, 1]
  end
end

update do
  if @state == :playing

    update_background

    case @mode
    when :cube  then apply_cube_physics
    when :ship  then apply_ship_physics
    when :wave  then apply_wave_physics
    end

    @player_shape.x = @player_x
    @player_shape.y = @player_y

    update_obstacles_and_platforms
    check_portal_collisions
    check_death_collisions

    @spawn_timer += 1
    if @spawn_timer >= @spawn_interval
      spawn_obstacle
      @spawn_timer = 0
    end

    update_score

    @ui_score_text.text = "Score: #{@score}"
    @ui_mode_text.text  = mode_display_name

    @bg_rect.color = bg_color_for_mode

  end
end

on :key_down do |event|
  if @state == :playing
    case @mode
    when :cube
      if (event.key == 'space' || event.key == 'up') && @on_ground
        @vel_y = JUMP_POWER
        @on_ground = false
      end
    when :ship
      if event.key == 'space' || event.key == 'up'
        @ship_flap = true
      end
    when :wave
      if event.key == 'space' || event.key == 'up'
        @wave_dir = -1
      end
    end
  end
end

on :key_up do |event|
  if @state == :playing
    if @mode == :ship && (event.key == 'space' || event.key == 'up')
      @ship_flap = false
    end
    if @mode == :wave && (event.key == 'space' || event.key == 'up')
      @wave_dir = 1
    end
  end
end

on :mouse_down do |event|
  if @state == :menu
    bx = 390; by = 370; bw = 300; bh = 70
    if event.x > bx && event.x < bx + bw && event.y > by && event.y < by + bh
      show_menu_ui(false)
      reset_game
      @state = :playing
    end
  elsif @state == :dead
    bx = 390; by = 400; bw = 300; bh = 65
    if event.x > bx && event.x < bx + bw && event.y > by && event.y < by + bh
      show_death_ui(false)
      reset_game
      @state = :playing
    end
  end
end

on :key_down do |event|
  if @state == :menu && (event.key == 'space' || event.key == 'return')
    show_menu_ui(false)
    reset_game
    @state = :playing
  end
  if @state == :dead && (event.key == 'space' || event.key == 'r' || event.key == 'return')
    show_death_ui(false)
    reset_game
    @state = :playing
  end
end

show