# Code Grail shows the text after ## as the name of the button.
.PHONY: run test install dmg release

run: ## Build the app and start it
	scripts/build-app.sh Debug
	open -n DerivedData/Build/Products/Debug/CodeGrail.app

test: ## Run the tests
	cd WorkspaceCore && swift test --enable-code-coverage

install: ## Build the app and replace the installed version
	scripts/install-app.sh

dmg: ## Build the dmg
	scripts/make-dmg.sh build

release: ## Publish a new version on GitHub
	scripts/make-dmg.sh
