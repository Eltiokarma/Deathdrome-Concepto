extends GutTest
## Contraseñas de Dominio (DomainPassword): ida y vuelta, errores al copiar y claves fijas.


func test_every_domain_and_credit_count_survives_the_round_trip() -> void:
	var seen: Dictionary = {}
	for domain: int in range(1, RoundManager.DOMAINS + 1):
		for credits: int in range(Balance.get_i("campaign.max_credits") + 1):
			var text: String = DomainPassword.encode(domain, credits)
			assert_eq(DomainPassword.decode(text), {"domain": domain, "credits": credits}, text)
			seen[text] = true
	assert_eq(seen.size(), RoundManager.DOMAINS * (Balance.get_i("campaign.max_credits") + 1),
			"Ninguna clave se repite")


## Si esto falla, el formato cambió y las claves que la gente ya apuntó dejan de valer.
func test_known_password_stays_the_same() -> void:
	assert_eq(DomainPassword.encode(2, 3), "RYX-MRF")


func test_accepts_the_ways_people_type_it() -> void:
	var text: String = DomainPassword.encode(2, 3)
	var expected := {"domain": 2, "credits": 3}
	assert_eq(DomainPassword.decode(text.to_lower()), expected)
	assert_eq(DomainPassword.decode(text.replace("-", "")), expected)
	assert_eq(DomainPassword.decode(" %s " % text.replace("-", " ")), expected)


func test_one_wrong_sign_is_always_rejected() -> void:
	var accepted: Array[String] = []
	for domain: int in range(1, RoundManager.DOMAINS + 1):
		var clean: String = DomainPassword.encode(domain, 3).replace("-", "")
		for index: int in range(clean.length()):
			for letter: String in DomainPassword.ALPHABET:
				if letter == clean[index]:
					continue
				var typo: String = clean.substr(0, index) + letter + clean.substr(index + 1)
				if not DomainPassword.decode(typo).is_empty():
					accepted.append(typo)
	assert_eq(accepted, [] as Array[String])


func test_rejects_garbage_and_out_of_range() -> void:
	for text: String in ["", "ABC", "ABC-DEF-GHJ", "O0I-1O0", "ñññ-ñññ"]:
		assert_eq(DomainPassword.decode(text), {}, text)
	assert_eq(DomainPassword.encode(0, 3), "")
	assert_eq(DomainPassword.encode(RoundManager.DOMAINS + 1, 3), "")
	assert_eq(DomainPassword.encode(2, -1), "")
	assert_eq(DomainPassword.encode(2, Balance.get_i("campaign.max_credits") + 1), "")
