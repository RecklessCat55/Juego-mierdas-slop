-- Tipos de las pruebas (estilo TestEZ) para luau-lsp:
--   luau-lsp analyze --definitions=@testez=testez.d.luau …
export type Expectation = {
	to: Expectation,
	be: Expectation,
	never: Expectation,
	ok: () -> Expectation,
	equal: (value: any) -> Expectation,
	near: (value: number, margin: number?) -> Expectation,
	a: (typeName: string) -> Expectation,
	throw: () -> Expectation,
}
declare function describe(name: string, body: () -> ()): ()
declare function it(name: string, body: () -> ()): ()
declare function expect(value: any): Expectation
