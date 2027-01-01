MODULE MovementSmoke;

IMPORT SYSTEM, GameGeometry;

TYPE Recorder = OBJECT
VAR x, y: FLOAT64;
	count*: SIGNED32;

	PROCEDURE &Init(px, py: FLOAT64);
	BEGIN
		x := px;
		y := py;
		count := 0
	END Init;

	PROCEDURE Changed(x0, y0, x1, y1: FLOAT64);
	BEGIN
		ASSERT((x0 = x) & (y0 = y));
		ASSERT((x0 = x1) # (y0 = y1));
		x := x1;
		y := y1;
		INC(count)
	END Changed;
END Recorder;

PROCEDURE BlockY(x, y, radius: FLOAT64): BOOLEAN;
BEGIN
	RETURN y <= 0
END BlockY;

PROCEDURE BlockX(x, y, radius: FLOAT64): BOOLEAN;
BEGIN
	RETURN x = -2
END BlockX;

PROCEDURE World(): GameGeometry.World;
VAR world: GameGeometry.World;
	regions: ARRAY 1 OF GameGeometry.Sector;
	wall: GameGeometry.Wall;
BEGIN
	NEW(world, 4);
	regions[0].ceiling := 2;
	ASSERT(world.SetSectors(regions));
	wall.neighbor := -1;
	wall.top := 2;
	wall.ax := -4;
	wall.ay := -4;
	wall.bx := 4;
	wall.by := -4;
	ASSERT(world.Add(wall));
	wall.ax := 4;
	wall.ay := -4;
	wall.bx := 4;
	wall.by := 4;
	ASSERT(world.Add(wall));
	wall.ax := 4;
	wall.ay := 4;
	wall.bx := -4;
	wall.by := 4;
	ASSERT(world.Add(wall));
	wall.ax := -4;
	wall.ay := 4;
	wall.bx := -4;
	wall.by := -4;
	ASSERT(world.Add(wall));
	world.Seal;
	RETURN world
END World;

PROCEDURE {TEST} AcceptedMovement*;
VAR world: GameGeometry.World;
	recorder: Recorder;
	x, y, feet: FLOAT64;
	count: SIGNED32;
BEGIN
	world := World();
	x := 0;
	y := 0;
	feet := 0;
	NEW(recorder, x, y);
	ASSERT(world.MovePlayerObserved(x, y, feet, 0.5, 0.5, 0.25, 0.875, 0.375, BlockY, recorder.Changed));
	ASSERT((ABS(x - 0.5) < 0.000001) & (y = 0) & (recorder.count > 1));
	count := recorder.count;
	ASSERT(world.MovePlayerObserved(x, y, feet, 0, 0, 0.25, 0.875, 0.375, NIL, recorder.Changed));
	ASSERT(recorder.count = count);
	ASSERT(~world.MovePlayerObserved(x, y, feet, 1000, 0, 0.25, 0.875, 0.375, NIL, recorder.Changed));
	ASSERT((recorder.count = count) & (ABS(x - 0.5) < 0.000001));
	x := 3.75;
	NEW(recorder, x, y);
	ASSERT(world.MovePlayerObserved(x, y, feet, 1, 0, 0.25, 0.875, 0.375, NIL, recorder.Changed));
	ASSERT((x = 3.75) & (recorder.count = 0))
END AcceptedMovement;

(* Split builds two sectors joined by a portal at x = 0; the left one spans floor 0 to ceiling 4. *)
PROCEDURE Split(floor, ceiling: FLOAT64; blocking: BOOLEAN): GameGeometry.World;
VAR world: GameGeometry.World;
	regions: ARRAY 2 OF GameGeometry.Sector;
	wall: GameGeometry.Wall;

	PROCEDURE Side(sector, neighbor: SIGNED32; ax, ay, bx, by: FLOAT64);
	BEGIN
		wall.sector := sector;
		wall.neighbor := neighbor;
		wall.blocking := blocking & (neighbor >= 0);
		wall.ax := ax;
		wall.ay := ay;
		wall.bx := bx;
		wall.by := by;
		ASSERT(world.Add(wall))
	END Side;

BEGIN
	NEW(world, 8);
	regions[0].ceiling := 4;
	regions[1].floor := floor;
	regions[1].ceiling := ceiling;
	ASSERT(world.SetSectors(regions));
	wall.texelsPerUnit := 1;
	Side(0, -1, -4, -4, 0, -4);
	Side(0, 1, 0, -4, 0, 4);
	Side(0, -1, 0, 4, -4, 4);
	Side(0, -1, -4, 4, -4, -4);
	Side(1, -1, 0, -4, 4, -4);
	Side(1, -1, 4, -4, 4, 4);
	Side(1, -1, 4, 4, 0, 4);
	Side(1, 0, 0, 4, 0, -4);
	world.Seal;
	RETURN world
END Split;

PROCEDURE {TEST} WalkingFollowsFloor*;
VAR world: GameGeometry.World;
	x, y, feet: FLOAT64;
BEGIN
	world := Split(-3, 4, FALSE);
	x := -2;
	y := 0;
	feet := 0;
	ASSERT(world.MovePlayer(x, y, feet, 4, 0, 0.25, 1, 0.375));
	ASSERT((ABS(x - 2) < 0.000001) & (feet = -3));
	world := Split(0.25, 4, FALSE);
	x := -2;
	feet := 0;
	ASSERT(world.MovePlayer(x, y, feet, 4, 0, 0.25, 1, 0.375));
	ASSERT((ABS(x - 2) < 0.000001) & (feet = 0.25));
	world := Split(0.25, 1.125, FALSE);
	x := -2;
	feet := 0;
	ASSERT(world.MovePlayer(x, y, feet, 4, 0, 0.25, 1, 0.375));
	ASSERT((x <= -0.25) & (feet = 0));
	(* Each axis alone must move the feet, so the check rejects the other one. *)
	world := Split(-3, 4, FALSE);
	x := -2;
	feet := 0;
	ASSERT(world.MovePlayerChecked(x, y, feet, 4, 1, 0.25, 1, 0.375, BlockY));
	ASSERT((ABS(x - 2) < 0.000001) & (y = 0) & (feet = -3));
	x := -2;
	feet := 0.25;
	ASSERT(world.MovePlayerChecked(x, y, feet, 1, 1, 0.25, 1, 0.375, BlockX));
	ASSERT((x = -2) & (ABS(y - 1) < 0.000001) & (feet = 0))
END WalkingFollowsFloor;

(* Fly moves a flyer of radius 0.25 and height 1 hovering at feet 1 from (-2, 0) by (4, 1). *)
PROCEDURE Fly(floor, ceiling: FLOAT64; blocking: BOOLEAN; VAR x, y: FLOAT64);
VAR world: GameGeometry.World;
	recorder: Recorder;
BEGIN
	world := Split(floor, ceiling, blocking);
	x := -2;
	y := 0;
	NEW(recorder, x, y);
	ASSERT(world.FlyObserved(x, y, 1, 4, 1, 0.25, 1, NIL, recorder.Changed));
	ASSERT((recorder.x = x) & (recorder.y = y) & (recorder.count > 0));
	ASSERT(ABS(y - 1) < 0.000001)
END Fly;

PROCEDURE Crosses(floor, ceiling: FLOAT64);
VAR x, y: FLOAT64;
BEGIN
	Fly(floor, ceiling, FALSE, x, y);
	ASSERT(ABS(x - 2) < 0.000001)
END Crosses;

PROCEDURE Blocked(floor, ceiling: FLOAT64; blocking: BOOLEAN);
VAR x, y: FLOAT64;
BEGIN
	Fly(floor, ceiling, blocking, x, y);
	ASSERT((x > -0.5) & (x <= -0.25))
END Blocked;

PROCEDURE {TEST} FlightClearance*;
BEGIN
	Crosses(-3, 4);
	Crosses(0.5, 4);
	Crosses(1, 2);
	Blocked(1.125, 4, FALSE);
	Blocked(1.5, 4, FALSE);
	Blocked(0, 1.5, FALSE);
	Blocked(0, 4, TRUE)
END FlightClearance;

PROCEDURE {TEST} FlightObstacles*;
VAR world: GameGeometry.World;
	recorder: Recorder;
	x, y: FLOAT64;
BEGIN
	world := Split(-3, 4, FALSE);
	x := 3;
	y := 0;
	ASSERT(world.FlyObserved(x, y, 1, 4, 0, 0.25, 1, NIL, NIL));
	ASSERT((x > 3.5) & (x <= 3.75));
	x := -2;
	NEW(recorder, x, y);
	ASSERT(world.FlyObserved(x, y, 1, 1, 1, 0.25, 1, BlockY, recorder.Changed));
	ASSERT((ABS(x + 1) < 0.000001) & (y = 0));
	ASSERT((recorder.x = x) & (recorder.y = y) & (recorder.count > 0))
END FlightObstacles;

PROCEDURE Rejects(x, y, feet, dx, dy: FLOAT64);
VAR world: GameGeometry.World;
	recorder: Recorder;
	px, py: FLOAT64;
BEGIN
	world := Split(-3, 4, FALSE);
	px := x;
	py := y;
	NEW(recorder, x, y);
	ASSERT(~world.FlyObserved(px, py, feet, dx, dy, 0.25, 1, NIL, recorder.Changed));
	ASSERT(recorder.count = 0);
	ASSERT((px = x) OR (x # x));
	ASSERT((py = y) OR (y # y))
END Rejects;

PROCEDURE {TEST} InvalidFlight*;
VAR nan: FLOAT64;
BEGIN
	nan := SYSTEM.VAL(FLOAT64, 07FF8000000000000H);
	ASSERT(nan # nan);
	Rejects(nan, 0, 1, 1, 0);
	Rejects(-2, nan, 1, 1, 0);
	Rejects(-2, 0, nan, 1, 0);
	Rejects(-2, 0, 1, nan, 0);
	Rejects(-2, 0, 1, 0, nan);
	Rejects(2000000, 0, 1, 1, 0);
	Rejects(-2, 0, 1, 1000, 0);
	Rejects(-2, 0, -0.5, 1, 0);
	Rejects(-3.9, 0, 1, 1, 0)
END InvalidFlight;

PROCEDURE {TEST} FiniteCrossings*;
VAR wall: GameGeometry.Wall;
	fraction: FLOAT64;
BEGIN
	wall.ay := -1;
	wall.by := 1;
	ASSERT(GameGeometry.Crossing(wall, -1, 0, 1, 0, fraction));
	ASSERT(fraction = 0.5);
	ASSERT(~GameGeometry.Crossing(wall, -1, 2, 1, 2, fraction));
	ASSERT(fraction = 0.5);
	ASSERT(~GameGeometry.Crossing(wall, -1, 0, -0.5, 0, fraction));
	ASSERT(~GameGeometry.Crossing(wall, 0, -1, 0, 1, fraction));
	ASSERT(GameGeometry.Crossing(wall, -1, 0, 0, 0, fraction));
	ASSERT(fraction = 1);
	ASSERT(~GameGeometry.Crossing(wall, 0, 0, 1, 0, fraction));
	ASSERT(GameGeometry.Crossing(wall, 1, 0, -1, 0, fraction));
	ASSERT(fraction = 0.5);
	ASSERT(~GameGeometry.Crossing(wall, MAX(FLOAT64), 0, 1, 0, fraction))
END FiniteCrossings;

PROCEDURE Do*;
BEGIN
	AcceptedMovement;
	WalkingFollowsFloor;
	FlightClearance;
	FlightObstacles;
	InvalidFlight;
	FiniteCrossings
END Do;

END MovementSmoke.
