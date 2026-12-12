extends GutTest

const HUMAN := GameIds.PLAYER_HUMAN
const A := GameIds.CARD_RAIDER
const B := GameIds.CARD_BARRICADE
const C := GameIds.CARD_STOLEN_GOODS_FENCE
const D := GameIds.CARD_SEIZED_WAREHOUSE


func test_purchase_removes_an_offer_from_the_deck_without_reordering() -> void:
	var state: Dictionary = _state()
	var personal: Dictionary = FactionMarket.owner(state, HUMAN)
	assert_eq(personal["slots"], [A, B])
	assert_eq(personal["deck"], [C, D])
	FactionMarket.consume(personal, C)
	assert_eq(personal["deck"], [D])
	assert_eq(personal["slots"], [A, B])
	assert_eq(personal["purchased"], [C])
	assert_true(GameStateValidator.validate_game_state(state)["ok"])
	_next_round(state)
	assert_eq(personal["slots"], [D, A])
	assert_eq(personal["deck"], [B])


func test_purchase_removes_an_offer_from_discard_without_reordering() -> void:
	var state: Dictionary = _state()
	_next_round(state)
	var personal: Dictionary = FactionMarket.owner(state, HUMAN)
	assert_eq(personal["slots"], [C, D])
	assert_eq(personal["discard"], [A, B])
	FactionMarket.consume(personal, A)
	assert_eq(personal["discard"], [B])
	assert_eq(personal["slots"], [C, D])
	_next_round(state)
	assert_eq(personal["slots"], [B, C])
	assert_eq(personal["deck"], [D])


func _state() -> Dictionary:
	var state: Dictionary = TestGameStateFactory.market_state("special_offers")
	state["campaign_context"] = CampaignMatchContext.build({
		"match_id": "special_offers", "character_id": "hero", "table_id": FactionIds.RAIDERS,
	}, {"faction_id": "", "unlocked_card_ids": [A, B, C, D]})
	state["faction_market"] = FactionMarket.create(state["campaign_context"])
	FactionMarket.refresh(state)
	return state


func _next_round(state: Dictionary) -> void:
	state["round"] += 1
	state["market"]["round"] = state["round"]
	FactionMarket.refresh(state)
