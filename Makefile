javascript_source = $(wildcard javascript/src/*)
assets = main.css main.js main.js.LICENSE.txt index.mustache icon.url
ruby_assets = $(addprefix ruby/assets/,$(assets))
java_assets = $(addprefix java/src/main/resources/io/cucumber/htmlformatter/,$(assets))
dotnet_assets = $(addprefix dotnet/Cucumber.HtmlFormatter/Resources/,$(assets))
dart_assets = dart/lib/src/assets.g.dart dart/THIRD_PARTY_NOTICES.txt

.DEFAULT_GOAL = help

help: ## Show this help
	@awk 'BEGIN {FS = ":.*##"; printf "\nUsage:\n  make <target>\n\nWhere <target> is one of:\n"} /^[$$()% a-zA-Z_-]+:.*?##/ { printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2 } /^##@/ { printf "\n\033[1m%s\033[0m\n", substr($$0, 5) } ' $(MAKEFILE_LIST)

prepare: $(ruby_assets) $(java_assets) $(dotnet_assets) $(dart_assets) ## Build and copy shared JavaScript assets

clean: ## Remove generated assets
	rm -rf $(ruby_assets) $(java_assets) $(dotnet_assets) $(dart_assets) javascript/dist
.PHONY: .clean

dart/lib/src/assets.g.dart: dart/tool/generate-assets.mjs javascript/dist/main.js javascript/dist/main.css javascript/dist/src/index.mustache javascript/dist/src/icon.url
	node $<

dart/THIRD_PARTY_NOTICES.txt: javascript/dist/main.js.LICENSE.txt
	cp $< $@

ruby/assets/%: javascript/dist/%
	cp $< $@

ruby/assets/%: javascript/dist/src/%
	cp $< $@

java/src/main/resources/io/cucumber/htmlformatter/%: javascript/dist/%
	cp $< $@

java/src/main/resources/io/cucumber/htmlformatter/%: javascript/dist/src/%
	cp $< $@

dotnet/Cucumber.HtmlFormatter/Resources/%: javascript/dist/%
	cp $< $@

dotnet/Cucumber.HtmlFormatter/Resources/%: javascript/dist/src/%
	cp $< $@

javascript/dist/src/index.mustache: javascript/dist/main.js

javascript/dist/src/icon.url: javascript/dist/main.js

javascript/dist/main.js.LICENSE.txt: javascript/dist/main.js

javascript/dist/main.css: javascript/dist/main.js

javascript/dist/main.js: javascript/package.json javascript/package-lock.json $(javascript_source)
	cd javascript && npm install-ci-test && npm run build
