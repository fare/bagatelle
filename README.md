# Bagatelle

Baby steps towards [TUNES](https://tunes.org).
See the vision document
[Creators, Turtles and Puppeteers:
  Three Axes of Runtime Reflection for Simpler, Safer Computing](https://arxiv.org/abs/2612.24412)
([my PDF](https://fare.tunes.org/files/cs/bagatelle-substrates2027.pdf))

See the [ROADMAP](doc/ROADMAP.md) towards implementing it.


## Status

There's nothing interesting in this repository,
except the [source for the vision document](doc/bagatelle-substrates2027.scrbl).

Any code you see here is vibe-coded stammering. Please ignore for now.


## Running the Code

I am using Gerbil v0.19 (from the current `v0.19-staging` branch) as my metasystem.

Run `make test` to execute the test suite.

For interactive use, start
`gxi -L ./bagatelle.ss` and try this at the REPL.


## SLOP BELOW

I am at the very early stages, and what is currently implemented is just
a trivial unary lambda-calculus interpreter.


```scheme
(def expr '((lambda (x) x) (lambda (y) y)))
(Closure-parameter (interpret expr))   ; y
(def s (step (initial expr)))
(State-control s)                     ; (lambda (x) x)
(run s)                               ; the identity closure
```

Gerbil's reader supplies S-expressions directly. A term is a symbol,
`(lambda (x) body)`, or `(operator operand)`. Only closures are values.
The interpreter checks forms as it reaches them, so errors in unused
lambda bodies can remain latent.

Each state contains control, a symbol-keyed association list and a
continuation. A closure saves its defining environment. An `Argument`
frame saves the caller's environment while the operator runs. An `Invoke`
frame holds the resulting closure while the operand runs. Entering the
body consumes that frame and extends the saved lexical environment.

Use `step` on a nonfinal state, `final?` to detect termination and
`run` to continue to a result. The interpreter leaves earlier states
intact, so a saved state can be stepped again.
