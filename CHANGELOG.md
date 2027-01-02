# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.4.0](https://github.com/sgerrand/ex_plain/compare/v0.3.5...v0.4.0) (2027-01-02)


### Features

* add a region option for workspaces hosted in the US ([#69](https://github.com/sgerrand/ex_plain/issues/69)) ([3f15e85](https://github.com/sgerrand/ex_plain/commit/3f15e8500b93fa4dcd1ec4762a0ffc6642e5bedc))
* report rate limits and optionally retry them ([#63](https://github.com/sgerrand/ex_plain/issues/63)) ([37f8d53](https://github.com/sgerrand/ex_plain/commit/37f8d53229e5133580920018c0b441fef45b180c))


### Bug Fixes

* **deps:** clear security advisories and audit packages in CI ([#64](https://github.com/sgerrand/ex_plain/issues/64)) ([a820e19](https://github.com/sgerrand/ex_plain/commit/a820e19aee07fb94ccbfb646cda0419a194eb123))
* repair operations that Plain's schema rejects ([#56](https://github.com/sgerrand/ex_plain/issues/56)) ([cfb6220](https://github.com/sgerrand/ex_plain/commit/cfb622013761fc8dc16621412d285ff5ab081b57))
* stop raising on valid responses from Plain ([#57](https://github.com/sgerrand/ex_plain/issues/57)) ([e8c9d3f](https://github.com/sgerrand/ex_plain/commit/e8c9d3f6d37e2b0ff8c6cf78ddc750cdb4111f9b))

## [0.3.5](https://github.com/sgerrand/ex_plain/compare/v0.3.4...v0.3.5) (2026-11-16)


### Bug Fixes

* **deps:** require req 0.6.1 or later and test against it ([#49](https://github.com/sgerrand/ex_plain/issues/49)) ([6045ac7](https://github.com/sgerrand/ex_plain/commit/6045ac7857342ec98e27058b55dcc1919e4edac2))

## [0.3.4](https://github.com/sgerrand/ex_plain/compare/v0.3.3...v0.3.4) (2026-10-26)


### Bug Fixes

* **deps:** bump req from 0.7.4 to 0.7.5 ([#40](https://github.com/sgerrand/ex_plain/issues/40)) ([792eac7](https://github.com/sgerrand/ex_plain/commit/792eac7522f4a841726636d34ac82db6c4a1debd))

## [0.3.3](https://github.com/sgerrand/ex_plain/compare/v0.3.2...v0.3.3) (2026-09-14)


### Bug Fixes

* **deps:** bump req from 0.6.3 to 0.7.2 ([#32](https://github.com/sgerrand/ex_plain/issues/32)) ([37eeb20](https://github.com/sgerrand/ex_plain/commit/37eeb20566f668c98ce75d5b14af0bed13b707a6))
* **deps:** bump req from 0.7.2 to 0.7.4 ([#36](https://github.com/sgerrand/ex_plain/issues/36)) ([53da205](https://github.com/sgerrand/ex_plain/commit/53da2059f1b4a0828d578487ec69128ce3e73193))

## [0.3.2](https://github.com/sgerrand/ex_plain/compare/v0.3.1...v0.3.2) (2026-08-04)


### Bug Fixes

* **deps:** bump req from 0.6.2 to 0.6.3 ([#29](https://github.com/sgerrand/ex_plain/issues/29)) ([023760f](https://github.com/sgerrand/ex_plain/commit/023760f99cc407aa2b0f4e32d0c84a4727e52331))

## [0.3.1](https://github.com/sgerrand/ex_plain/compare/v0.3.0...v0.3.1) (2026-06-29)


### Bug Fixes

* **deps:** bump req from 0.5.17 to 0.6.2 ([#22](https://github.com/sgerrand/ex_plain/issues/22)) ([1008d9a](https://github.com/sgerrand/ex_plain/commit/1008d9af006e4b2fc38f639767da83be899ab8f5))

## [0.3.0](https://github.com/sgerrand/ex_plain/compare/v0.2.0...v0.3.0) (2026-04-20)


### Features

* **client:** set a default receive_timeout of 30s ([#8](https://github.com/sgerrand/ex_plain/issues/8)) ([b82c641](https://github.com/sgerrand/ex_plain/commit/b82c641eb5f17291db07c38f84aabf586d6c8095))
* **webhooks,customer_groups:** introduce typed structs ([#9](https://github.com/sgerrand/ex_plain/issues/9)) ([5f4ac11](https://github.com/sgerrand/ex_plain/commit/5f4ac117773282bb0099bf869d0bb3fbe819c61d))


### Bug Fixes

* **client:** check for GraphQL errors before data on 200 responses ([#4](https://github.com/sgerrand/ex_plain/issues/4)) ([cece2b1](https://github.com/sgerrand/ex_plain/commit/cece2b1102bcf2a1e7a7784be98c361326e23c16))
* **components:** omit dividerSpacingSize key when no spacing_size given ([#3](https://github.com/sgerrand/ex_plain/issues/3)) ([270aecf](https://github.com/sgerrand/ex_plain/commit/270aecf59bcddd1dc4e4a01e2cb0c6b0a7a7a02b))
* **customers:** raise on unrecognised upsert result values ([#6](https://github.com/sgerrand/ex_plain/issues/6)) ([e54ec0a](https://github.com/sgerrand/ex_plain/commit/e54ec0a7ebd55b6c80759af36c97e1c75237781c))
* **date_time:** raise a clear error when iso8601 key is missing ([#7](https://github.com/sgerrand/ex_plain/issues/7)) ([3a6e603](https://github.com/sgerrand/ex_plain/commit/3a6e603b0846a64b0c56da609dc3707e6710201b))

## [0.2.0](https://github.com/sgerrand/ex_plain/compare/v0.1.0...v0.2.0) (2026-04-20)


### Features

* add core client infrastructure and shared types ([ea3f595](https://github.com/sgerrand/ex_plain/commit/ea3f595b3ec25507a88332f8027de52e27c271ca))
* add domain modules for all Plain API resources ([1a7bf06](https://github.com/sgerrand/ex_plain/commit/1a7bf06ecbc86fb7b72b6b1145350f96b6473408))
* add domain structs for all Plain API resources ([d6145a2](https://github.com/sgerrand/ex_plain/commit/d6145a21e81ef9f44c97cf490fb46f73b97a5edd))
* add ExPlain.CustomerGroups module for listing and fetching customer groups ([0e1595c](https://github.com/sgerrand/ex_plain/commit/0e1595c97702b4c4308ef6fd57248e7b335701ca))
* add GraphQL operations and component builders ([451ca0b](https://github.com/sgerrand/ex_plain/commit/451ca0b1dc6c686fc5aba294ae21e9fdba4408a0))
* implement ExPlain.new/1 entry point and add tests ([303f841](https://github.com/sgerrand/ex_plain/commit/303f84143ce2a61c2f4c999f9c80d1da97916267))

## 0.1.0 (2026-04-20)

Initial release.
