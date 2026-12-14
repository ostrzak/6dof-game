extends RefCounted

const CONSENT := "https://rainn.org/share-the-facts/consent-101-respect-boundaries-and-building-trust/"
const SIZE_REVIEW := "https://pubmed.ncbi.nlm.nih.gov/25487360/"
const MANHOOD := "https://www.theguardian.com/lifeandstyle/2017/may/27/me-and-my-penis-100-men-reveal-all"


static func open(url: String, button: Button) -> void:
	if OS.shell_open(url) != OK:
		DisplayServer.clipboard_set(url)
		button.text = "Link copied"
