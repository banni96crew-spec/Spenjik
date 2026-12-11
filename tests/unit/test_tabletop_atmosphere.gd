extends GutTest

const REQUIRED_TABLETOP_ASSETS: Array[String] = [
	"res://assets/ui/tabletop/table_wood_border.png",
	"res://assets/ui/tabletop/table_felt_green_worn.png",
	"res://assets/ui/tabletop/table_wear_scratches.png",
	"res://assets/ui/tabletop/table_vignette.png",
	"res://assets/ui/tabletop/prop_cigarettes.png",
	"res://assets/ui/tabletop/prop_ashtray.png",
	"res://assets/ui/tabletop/prop_money_stack.png",
	"res://assets/ui/tabletop/prop_receipt.png",
	"res://assets/ui/surfaces/surface_folder_dossier.png",
	"res://assets/ui/surfaces/surface_recess_inset.png",
	"res://assets/ui/surfaces/surface_header_brass_dark.png",
	"res://assets/ui/surfaces/surface_player_nameplate.png",
	"res://assets/ui/tabletop/prop_shadow_blob.png",
	"res://assets/ui/tabletop/table_felt_center_glow.png",
	"res://assets/ui/surfaces/surface_ledger_sheet.png",
	"res://assets/ui/surfaces/decal_paperclip.png",
	"res://assets/ui/surfaces/decal_stamp_red.png",
]

const STYLE_RESOURCES: Array[String] = [
	"res://themes/surfaces/style_zone_felt_hint.tres",
	"res://themes/surfaces/style_recess_inset.tres",
	"res://themes/surfaces/style_header_brass_dark.tres",
	"res://themes/surfaces/style_dossier_folder.tres",
	"res://themes/surfaces/style_ledger_sheet.tres",
]


func test_tabletop_assets_exist_on_disk() -> void:
	for path: String in REQUIRED_TABLETOP_ASSETS:
		assert_true(FileAccess.file_exists(path), path)


func test_tabletop_style_resources_load() -> void:
	for path: String in STYLE_RESOURCES:
		var style: StyleBox = load(path)
		assert_not_null(style, path)
		assert_true(style is StyleBox, path)


func test_tabletop_background_scene_instantiates() -> void:
	var packed: PackedScene = load("res://scenes/ui/widgets/TabletopBackground.tscn")
	assert_not_null(packed)
	var instance: Node = packed.instantiate()
	assert_not_null(instance)
	assert_not_null(instance.get_node_or_null("WoodBorder"))
	assert_not_null(instance.get_node_or_null("FeltSurface"))
	assert_not_null(instance.get_node_or_null("Vignette"))
	assert_not_null(instance.get_node_or_null("Props/Cigarettes"))
	instance.free()


func test_game_screen_has_tabletop_background_and_zone_styles() -> void:
	var packed: PackedScene = load("res://scenes/ui/screens/GameScreen.tscn")
	assert_not_null(packed)
	var screen: GameScreen = packed.instantiate()
	assert_not_null(screen.get_node_or_null("TabletopBackground"))
	var felt_hint: StyleBox = load("res://themes/surfaces/style_zone_felt_hint.tres")
	var recess_style: StyleBox = load("res://themes/surfaces/style_recess_inset.tres")
	var dossier_style: StyleBox = load("res://themes/surfaces/style_dossier_folder.tres")
	var left: PanelContainer = screen.get_node("%LeftOpponentZone")
	var center: PanelContainer = screen.get_node("%CenterTable")
	var side: PanelContainer = screen.get_node("%SideInfoColumn")
	assert_eq(left.get_theme_stylebox("panel"), felt_hint)
	assert_eq(center.get_theme_stylebox("panel"), recess_style)
	assert_eq(side.get_theme_stylebox("panel"), dossier_style)
	screen.free()


func test_setup_screen_hides_tabletop_props_when_game_screen_hidden() -> void:
	var root_packed: PackedScene = load("res://scenes/game/GameRoot.tscn")
	assert_not_null(root_packed)
	var root: GameRoot = root_packed.instantiate()
	add_child_autofree(root)
	await get_tree().process_frame
	var game_screen: GameScreen = root.get_node("%GameScreen")
	var receipt: CanvasItem = game_screen.get_node("TabletopBackground/Props/Receipt")
	assert_false(game_screen.visible)
	assert_false(receipt.is_visible_in_tree())
	root._show_game()
	await get_tree().process_frame
	assert_true(game_screen.visible)
	assert_true(receipt.is_visible_in_tree())


func test_game_screen_topology_paths_unchanged() -> void:
	var screen: Node = load("res://scenes/ui/screens/GameScreen.tscn").instantiate()
	assert_not_null(
		screen.get_node_or_null(
			"TabletopMargin/TabletopLayout/TableWorkspace/CenterColumn/"
				+ "CenterTable/CentralPhaseArea/PhasePanels/MarketPanel"
		)
	)
	assert_not_null(
		screen.get_node_or_null(
			"TabletopMargin/TabletopLayout/TableWorkspace/SideInfoColumn/SideInfo/ContractPanel"
		)
	)
	screen.free()
