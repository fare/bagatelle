#lang scribble/acmart @sigplan @screen @review @nonacm
@; Substrates 2027 submission (ACM SIGPLAN format, as required by the call).
@; Build with: scribble --pdf bagatelle-substrates2027.scrbl

@title{Creators, Turtles and Puppeteers}
@subtitle{Three Axes of Runtime Reflection for Simpler, Safer Computing}

@author[#:affiliation @affiliation[#:institution "FormalFoundry.ai"
                                   #:country "USA"]
        #:email @email{fare@"@"gmail.com}]{François-René Rideau}

@abstract{
  Orthogonal persistence, migration of running processes
  across machines and processor architectures, live reoptimization,
  dynamic software upgrades and security based on fine-grained capabilities—these features
  have each been separately achieved before through heroic engineering.
  I argue that a reflective architecture can automatically provide
  all these features together to every program,
  thereby significantly simplifying software development.
  To describe this architecture, I distinguish three axes of reflection,
  deconflating overloaded meanings hidden behind the prefix “meta”:
  evaluation stages (@emph{ante}/@emph{post}: what prepares a computation),
  implementation layers (@emph{hypo}/@emph{hyper}: what implements it),
  and control planes (@emph{back}/@emph{front}: who controls it).
  A general concept of migration, defined as changing the implementation
  of a running computation while preserving its specified observations,
  then emerges as a single basic system service:
  it subsumes persistence, mobility, moving garbage collection, JIT compilation,
  console virtualization, instrumentation, and more.
  I offer formal concepts of observability and faithful implementation
  on which the system's soundness rests.
  I explain how keeping back-computations separate from the computations they control
  enables a much safer division of authority between software components than do libraries,
  improves performance and flexibility compared to service-oriented architecture,
  and empowers users to adapt and control their own computations in ways
  unforeseen by the original programmers.
  Finally, I explain why AI-generated code checked with formal methods
  makes such systems newly affordable, and newly necessary.
  As a first experiment, I propose Bagatelle, a deliberately minimal prototype,
  to answer a question:
  can a computation be interrupted at an arbitrary point under one implementation
  and resumed under a very different one, with mechanically checked guarantees?
  Join me in building it to find out.
}

@keywords{reflection, orthogonal persistence, process migration,
object capabilities, full abstraction, evaluation stages, implementation layers, control planes,
metaprogramming, security, formal methods, AI}

@(require scriblib/footnote
          ;;(except-in scribble/base author title)
          ;;scriblib/bibtex
          ;;scribble/core
          ;;scribble/manual
          ;;scriblib/autobib
          ;;scribble-abbrevs
          ;;scribble/html-properties
          ;;scribble/latex-properties
          ;;scriblib/render-cond
          ;;scribble/minted
          ;;syntax/parse/define
          "bibtex-unused.rkt")

@(define-values (~cite citet generate-bibliography unused-bibtex-keys report-unused-bibtex)
  (setup-bibtex "bagatelle.bib"))
@(define (~nocite . x) (let ((_ (apply ~cite x))) (void)))


@section{Introduction}

In the 1990s, I launched the TUNES project @~cite{Rideau1995}
with the vision of a reflective computing system,
in which persistence, migration, upgrades and security
would be services the system provides to every program,
rather than features each program must implement for itself.
The ideas were sound, but too costly to implement at the time.
This paper revisits that vision, drawing on my thesis @;TODO CITE,
and argues that it is now within reach thanks to modern AI coding.
I start with a story of what using a reflective system might feel like,
and how it could improve upon the experience of today's software.
I then develop a theory of the architecture that could make the story possible,
and its consequences for how software may be structured and developed.
Finally, I present Bagatelle, a deliberately minimal prototype,
as a first experiment towards this vision.

In the vocabulary of the Substrates workshop, a reflective system is a substrate
in which adapting a running computation is a first-class operation rather than an exploit.
Each computation is controlled by a back-computation
that can intercept its I/O and modify its implementation,
with the user holding full authority over the backmost control plane.
Back-computations can be inspected, replaced, combined and recombined at runtime,
inlined with their front-computations and untangled from them,
to provide new services or adapt to changing situations.

@section{A Little Story}

You’re running a long simulation as part of a research project.
Personal affairs call you away, so
you leave the simulation running on your x86-64 desktop at work.
While you’re away, someone pulls the plug on your desktop.
No big deal: When the power comes back,
the simulation resumes from where it left off,
even though you and the other developers put exactly zero effort into
saving, restoring or checkpointing the simulation.
[That’s orthogonal persistence @~cite{Liedtke1993 Atkinson1995 Rideau2024}.]

When you return a few months later, you move the running simulation to
your new AArch64 laptop without having to restart it. [That’s process migration.] @;TODO CITE
On the laptop, the simulation takes advantage of the latest compiler optimizations.
Perhaps the compiler can now run part of the simulation on the GPU or NPU,
something it couldn’t do when you started the experiment.
[That’s transparent reoptimization.] @;TODO CITE

Meanwhile, the simulation stays connected to the services it was using.
The system keeps track of which machine is running the simulation and
ensures that only one instance runs at a time.
Your authorized collaborators can keep following the simulation
without changing their configuration (well, when your laptop is online):
The system preserves the simulation’s identity across the move.
[That’s distributed process management.] @;TODO CITE
The cryptographic protocols, graphical user interface and storage backends
have all been upgraded without the running application noticing.
[That’s dynamic software upgrade.] @;TODO CITE

At some point, you want the simulation to produce a report of its results so far.
The process has no ambient authority to access the filesystem;
it instead asks the system for an appropriate output file.
[That’s security through object capabilities.] @;TODO CITE
You’re running the simulation interactively, so the system opens a file selector.
The window explains what you’re choosing and what authority you’re granting.
With the file selector, you browse your filesystems,
including mirrored network storage,
starting from sensible defaults based on your previous choices.
[That’s a dynamic security control plane with user interactivity.] @;TODO CITE
The computation receives an opaque handle that lets it write the report
and pass the file’s identity to the UI without passing along the authority to write.
[That’s capability attenuation.] @;TODO CITE
The UI can use its own authority to show you the filename.
The computation itself has no way to even learn the filename,
much less access other files.
It can only supply a blob, once, to become the contents of the file.
[That’s the principle of least authority.] @;TODO CITE

Network access similarly goes through proxies, so
the computation sees neither network addresses nor cryptographic keys.
Separate programs handle the network traffic on the simulation’s behalf.
Even if, God forbid, malicious actors found a way to inject code
into your process, they could exercise only the authority the simulation already has.
They could corrupt or crash the simulation, poison the results you and your collaborators see
and write a false report that passes the external checks on its format.
But they couldn’t browse your files or extract your private keys,
since the simulation itself has no authority to do either.
Of course, if important decisions hinge on the simulation results,
this could be damning enough. So avoid writing your simulation in a language
that promotes vulnerability to code injection.

The common theme is what the application programmers do not write—because
the system handles it implicitly.
Programmers can introduce no error, no security vulnerability,
no fragility, no treacherous interface and no technical debt, and
waste no human time, no AI tokens and no scarce resources
on parts of a program they never have to write.

@section{The Power of Reflection}

This kind of story seems fantastic given the operating systems of 1956 to 2026.
Each feat described has been achieved before, through heroic engineering.
But how many can you afford to combine in a single application?
And how many can you add years later without the programmers having anticipated them?
Yet I claim that all these feats, and more,
can easily be achieved and combined for all programs written for my system
without application programmers having to write anything about them. How is that possible?

The secret is @emph{runtime reflection}:
the ability for a system to meaningfully manipulate the semantics of computations—at runtime.
By dynamically intercepting and instrumenting the behavior of software @emph{while it is running},
a system can automatically and efficiently persist live computations,
migrate them, decompile and recompile them, manage their execution,
change at runtime what user interface or cryptographic protocols they use,
intercept high-level I/O requests, or enforce their security,
all without the programs themselves having to do anything about any of it.@note{Some people will scoff:
“But aren’t reflection and semantics antithetical?
Reflection means changing the behavior of computations at runtime,
while semantics is supposed to tell us in advance how those computations will behave.”
But the two actually go great together once you realize that behavior can be divided between
@emph{what} users care about and @emph{how} it is done,
and that you can achieve this @emph{what} better by adapting that @emph{how} to changing circumstances.}

The rise of AI capable of generating massive amounts of code
makes pervasive reflection both technically feasible and economically necessary.
I’ll start with economic necessity:

@itemlist[
@item{Reflection enables radically simpler code:
simpler to generate, to understand, to maintain, to prove correct, to explain, to trust—all
growing concerns in an age of code abundance.}
@item{Reflection makes each piece of code more valuable by letting it
survive more changes and serve in more contexts.
It also makes it cheaper for programmers to change their minds, even after deployment,
and explore, adapt, upgrade and evolve their software.}
@item{AIs can thus do more, faster, cheaper, with fewer tokens—and
produce artifacts beyond what is possible without reflection, pushing the frontier.
Economic competition will thus make it unavoidable.}]

Conversely, advances in AI lifted the obstacles I faced in the 1990s
when I set out to make reflection ubiquitous with my TUNES project:

@itemlist[
@item{Even techniques that simplify the resulting software
can take considerable expertise to implement.
Many programmers struggle with recursion, let alone metaprogramming.}
@item{Some techniques involve tight semantic coupling.
Each optimization may require corresponding changes to the machinery
for observing a computation and to the proofs that both remain correct.
Keeping them in sync was hard to do by hand, costly to automate in the 1990s,
and prohibitively expensive to retrofit to existing code.}
@item{Funding was not available for techniques that jeopardize the software architecture
and economic model of incumbents
(reflection breaks the way software is currently distributed, operated and priced).}]

I’m betting that cheap AI and formal methods together change the economics.
AI can take on work for which I couldn’t afford to hire specialists.
Formal methods can check the tricky bits.
And the economic models are being disrupted right now.
2027 is a great opportunity to adopt runtime reflection as software is getting reinvented.

Bagatelle is my first foray into using AI to generate a reflective system
as foreseen by my TUNES project since the mid-1990s.
I’m starting with a minimal system (a unary λ-calculus interpreter),
and will incrementally grow it into one that has all the features I want.
As soon as it makes sense, I will add the ability to
interrupt a computation halfway through a function application and
resume it under a different implementation of the language.
Everything else will grow from there.
Can I implement a small language twice, independently, and
have an outside controller interrupt a computation in that language
at an arbitrary point while executing under one implementation,
recover its abstract state and resume it under the other implementation,
with mechanically checked guarantees?
Can the migration procedure be automatically deduced from the implementations?
That will be the challenge for Bagatelle.

@section{Three Axes of Reflection}

Reflection is widely considered a dirty, unsafe escape hatch.
Once a system can inspect and modify “itself”, which guarantees still hold?
Few dare ask. Fewer can answer.
Legacy systems treat reflection as a way to bypass the system’s own semantic constraints,
offered and used out of necessity, yet covered with shame and left unformalized.

The reflection I propose takes a principled form, in which
the entity doing the manipulating is (almost) always distinct from the entity being manipulated.
The relationship between them comes with well-defined semantic constraints
that the reflective architecture enforces.

The literature often uses the same prefix “meta” for several
very different phenomena related to reflection.
I will distinguish three axes of reflection, and use a different pair of prefixes for each.

These prefixes apply to various entities:

@itemlist[
@item{A @emph{program} is a static specification in code
that you write, compile, ship and audit.}
@item{A @emph{computation} is a dynamic execution of code
that you interrupt, observe, checkpoint, migrate and resume.}
@item{An @emph{object} is an entity at rest within a computation,
with state and identity (if only at some hypo-level).
Examples include numbers, functions, records, file handles, widgets, etc.}
@item{A @emph{state} is the value currently held by a computation or by an object within it.}
@item{An @emph{effect} is a change visible to observers
as a computation transitions from one state to another.}]

@subsection{Evaluation Stages}

The first axis of reflection concerns @emph{evaluation stages}.
In the familiar case, a “metaprogram” generates a “base program”.
I call the former an @emph{ante-program} and the latter a @emph{post-program}.
More generally, an @emph{ante-computation} constructs the program, the state, or both,
from which a @emph{post-computation} proceeds.
That state may be the initial state of a brand-new computation
or the state at which an old computation resumes under a new implementation.
In diagrams, I put the ante-computation on the left and the post-computation on the right.

In the simulation story above, the laptop’s compiler is an ante-program for the
AArch64 binary that will implement the simulation on the laptop.
However, the simulation as a whole started long before,
with an x86-64 compiler as an earlier ante-program.
Macros, code generators, and compilers are familiar examples of ante-programs.
So is the program that takes the state of the simulation recovered on the desktop
and constructs the state from which the laptop will resume it.
Notice how evaluation stages interleave.
An ante-computation need only precede the particular post-computation it prepares,
which can be a small part of a larger computation.
The simulation can run for months at stage 0
before the controller invokes a compiler at stage -1
to prepare its next stretch of execution at stage 0.
Ahead-of-time compilation, where applicable, imposes a convenient global order on these stages.
But just-in-time compilation illustrates the more general case.

Though “ante” etymologically means “before”,
staging is not about temporal but semantic precedence between computations:
The ante-computation generates a representation that the post-computation evaluates.
Thus, if a computation produces a list of bytes that another computation sums,
that is ordinary dataflow;
but if the later computation instead interprets those bytes
as virtual machine instructions or source code, that is staging.
The notion assumes an ontological distinction,
however slim or circumstantial, between code and data.

This axis of reflection, known as @emph{generative metaprogramming},
is well understood in theory and practice.
Racket, Scheme and other Lisps have long supported it, and lately
many mainstream languages have adopted underpowered variants of it.
I think mainstream programmers still vastly underuse it.

@emph{Ante-computations answer the question “What prepares this computation to run?”}

@subsection{Implementation Layers}

The second axis of reflection concerns @emph{implementation layers}, in which
“meta-computations” (or their “meta-objects”) are the concrete representations
of some more abstract “base computations” (and their “base objects”).
When one computation implements another, I call
the one doing the implementing the @emph{hypo-computation}, and
the one being implemented the @emph{hyper-computation}.
In diagrams, I put the more abstract hyper-states above and the hypo-states below.@~cite{Rideau2018Climbing}

In the story above, the x86-64 computation on your desktop and
the AArch64 computation on your laptop are two different hypo-computations.
They implement consecutive portions of a single hyper-computation, the simulation,
which may later continue under yet another implementation.
Some languages use “meta-objects” to specify how to implement
objects, classes, or methods efficiently.
In CLOS, the Common Lisp Object System, a meta-object can
play the role of a hypo-object, a back-object (as described below), or both.

Note that “hypo” and “hyper” are relative to one pair of computations
related by an implementation; each “hypo-computation” is in turn the
hyper-computation of another, down to the hardware that actually runs the computation.
Towers of hyper- and hypo-computations enable reasoning at multiple levels
of abstraction, the right one for each problem,
instead of drowning in the combinatorial explosion of a computation with
all the features together fully expanded at all times.

There is no widespread general theory of implementations
(my thesis @~cite{Rideau2018Reconciling} has one, but it’s not widespread);
yet the intuition for implementation as such seems widespread enough
among the few who care (language implementers and semanticists),
and plenty of people have theories of it that are sufficient for their immediate needs.
The property I call @emph{observability} in my thesis,
which generalizes PCLSRing @~cite{Bawden1989},
is essential throughout this project:
it allows a controller to interrupt a running hypo-computation
and roll back or roll forward its hypo-state to a stable hypo-state from which a hyper-state
(state of the hyper-computation) can be observed.
Observability enables automatic checkpointing and migration to different hardware.
Recovery after power loss further requires a durable record of those checkpoints
from which to reconstruct the computation.

@emph{Hypo-computations answer the question “What implements this computation?”}

@subsection{Control Planes}

The third and least understood axis of reflection concerns @emph{control planes}
(my generalization of a common term), wherein other kinds of “meta-computations”
control the behavior of other “base computations”,
intercept or enact their side effects, etc.
I instead call @emph{back-computations} the entities doing the controlling and interception,
and @emph{front-computations} those being controlled.
In 3D diagrams, I put the controlled front-computations in the foreground,
the controlling back-computations in the background.

Back-computations are the oft-neglected kind of “meta” that, when done properly,
can unlock all the features I have been discussing.
They provide their front-computations with effects and features
that the front-program does not implement.
Their interface resembles that of a condition handler in Lisp,
or an effect handler in some functional languages:
they intercept events to and from the front-computation and act accordingly.
The crucial difference is separation:
a back-computation has its own state, its own storage, its own capabilities,
and its own lifecycle, often disjoint from those of its front-computations.

Consider a file selector implemented as a library
that browses directories using the application’s own authority.
To let you browse all your files, the application needs access to all of them.
Malicious code injected into the application can exercise that same authority.
If instead a separate back-computation does the browsing,
the front-computation can ask you to select a file without acquiring that authority.
A trivial library imports the file-selector protocol
and transmits requests to the back-computation.

Across its lifetime, the same computation may be controlled by several distinct back-computations
that are upgraded, customized, switched to better fit the situation, etc.
A back-computation may also at any time control an evolving set of one or more front-computations.
The overall back-computation at all times has the authority to move the simulation,
modify its underlying implementation and redirect its interactions.
In practice, a back-computation forfeits the authority it doesn’t need
and divides the rest among sub-computations, while ultimate authority recedes further back,
as discussed below.

@emph{Back-computations answer the question “Who controls the running computation?”}@note{A rough analogy for front- and back-computations is that of a puppet stage.
The front-program specifies the “script”, the story that the user sees,
executed as a front-computation.
The back-computation then dynamically specifies how the script is achieved.
A good puppeteer may achieve the same effects in different ways
depending on circumstances and on what resources are available
(the “strings” with which to pull the puppets).
Then the puppeteer also has to manage effects the audience must never see.
So you realize the puppeteer is himself a puppet in the hands of another puppeteer, and so on,
all in the service of telling the same story to the audience.}

@section{Reflective Architecture}

@subsection{Weaving in 3D}

The proposed architecture for TUNES and its first prototype, Bagatelle,
allows programmers to specify behavior in terms of entities
that have some extent along each of the three axes:

@itemlist[#:style 'ordered
@item{The computation may include one or more stages of evaluation,
from antemost to postmost.
At deployment the system may introduce further stages,
for instance an ante-computation that preprocesses the source
or prepares the state from which execution will resume.
Thus, for the sake of bitwise reproducibility, the simulation might come bundled
with an exact compiler version, set of options and target architecture.
The specification may also have to fix the order of operations,
approximations, rounding modes, and any other choices that can affect the resulting
bit patterns.@note{Specifying too many low-level details may negatively affect performance
when migrating a computation to a different architecture, even a slightly different one.
At that point, a user with sufficient authority may use a back-computation
to relax those requirements, and only observe the computation
at a higher level of abstraction.
If bitwise reproducibility is still required (e.g. for independent verification),
the user may then specify an equally detailed behavior that better fits his new hardware.
The user can keep the state produced by the previous strategy.
To let auditors reproduce the actual run bit for bit,
he would record both strategies and the exact state at the switch,
or enough information to recompute it.
Continuing with the original strategy might have produced different results.}}
@item{The computation may include one or more layers of implementation,
from a most abstract hyper-computation to a most concrete hypo-computation.
When deployed, the system may include further implementation layers below
to reach the hardware in one of various paths.
For the sake of reproducibility,
the simulation might specify behavior down to individual x86-64 instructions.
Migrating to AArch64 could then involve emulating those instructions,
at some cost in performance.@note{The interplay between the hypo- and hyper-computations is not just one-way.
The system can use abstract interpretation, type inference or control-flow analysis
to compute an abstraction common to all executions of the computation’s program,
and thus also a hyper-computation of the computation.
The system can then use this abstraction to implement the computation
with corresponding optimizations or error handlers.
For the opposite detour, the fastest way to compute a higher-level abstraction
is sometimes to run a lower-level implementation of it,
as in normalization-by-evaluation.}}
@item{The computation may include one or more planes of control,
from a most user-visible front-computation
to a most behind-the-scenes puppeteering back-computation;
when deployed, the system may include further planes in the front
(if it’s itself a back-computation) or in the back (always).
Thus, a simulation that itself has no direct console or disk access
may be transported with various back-computations that bundle with it
a graphical console, files to which it writes reports, etc.@note{What exactly do you want to migrate?
When you migrate the simulation from your desktop to your laptop as you travel,
you might want its console to follow and appear on your laptop screen.
When you further migrate the simulation to a beefy server for performance,
you might want its console to stay on your laptop screen.
The user interface should make it easy to specify which parts move and which stay put.}}]

@subsection{General-Purpose Migration as a Basic Feature}

Migration can be generalized from “just” migrating a computation from one machine to another,
to any significant change of the underlying implementation of a computation while it is running.
In my terminology, a back-computation migrates its front-computation
by changing the hypo-computation that implements it while preserving
the same hyper-computation, up to the observations specified at that layer.
On a legacy operating system, moving a running computation between processor architectures
is an extraordinary special-purpose feat like
@hyperlink["https://www.youtube.com/watch?v=cIpBpGQ0XTI"]{changing tires while driving};
for TUNES, @hyperlink["https://www.youtube.com/watch?v=sjZ5I8l32CI"]{it is Tuesday}.

Until you formalize the hyper/hypo axis of implementation layers
and the observability property, general-purpose migration sounds like an impossible dream.
Once you have formalized them, it sounds trivial.
Then you realize you also need the other two axes.
What prepares the new hypo-computation to take over where the old one left off?
That’s where the ante/post axis comes in.
And who decides when to migrate, and which implementation to use?
That’s where the front/back axis comes in.

Suppose you already have interpreters for both machines.
You still have to construct the state from which
the second interpreter will continue the computation begun by the first.
That construction is itself an ante-computation.
And in the general case, who says you’ve written the second interpreter already?
You may have to generate it on the spot, specialized to
the program, its current state and the machine you just decided to run it on.@note{A conventional ahead-of-time compiler can get away with only dealing
with a program at the beginning of its execution.
But the decision to migrate can happen at any point during execution!
Observability lets the controller reach a stable hypo-state
from which to recover a corresponding hyper-state.
The ante-computation must then construct
a destination hypo-state for a new implementation,
from which to resume, all in the middle of the execution.
Suppose the simulation has just written its report:
after resuming, it mustn’t have a fresh opportunity to use its one-shot file write handle.
Each layer involved in the migration imposes its own semantic constraints.
Enforcing them requires expensive expertise.
Leaving them unenforced can lead to crashes, data corruption and security vulnerabilities,
all of them also expensive.
The difficulty of doing all that, correctly, may explain why no one bothered with it
before the advent of AI-assisted programming.
I want to see how well AI can satisfy these constraints and provide
mechanically checkable proofs that it does.}

Migration is the most basic service in a reflective system.
Once you look at computations in terms of implementation layers,
you realize that migration covers
persistence (checkpointing data to disk) and
mobility (moving computations to other machines),
but also moving garbage collection
(updating concrete memory locations for objects in an abstract graph),
JIT compilation (switching the implementation strategy of code blocks),
console virtualization (attaching and detaching a computation from a screen, keyboard, etc.),
dynamic instrumentation (e.g. for access control, resource accounting, or omniscient debugging),
and much more, as a single general-purpose abstraction.

@subsection{Explicit Control Planes}

In a reflective architecture, each computation is
the front-computation to a back-computation separate from it
that manages the front-computation’s implementation and its interactions with the outside world.
Each capability to act outside the computation is a handle to a back-object managed
by its back-computation.

Legacy operating systems have no exact equivalent of a back-computation,
each aspect of it being (often badly or coarsely) managed by different low-level tools:
a monitor, shell, container, hypervisor, administrative console, task manager, debugger,
display manager, I/O router, service daemon, pty wrapper, process group leader, etc.

In a reflective system, back-computations can be added, changed or removed at runtime
by a back-back-computation with suitable authority.
The user can always access his “backmost” computation with his full authority,
and typically does all his work in virtual environments with restricted authority (à la Qubes OS).
On multiuser machines, an administrator may have an even further back-computation
with even more authority.
Alternatively, much back-programming power may be explicitly forfeited
by running computations in an opaque “secure enclave”.

Each back-computation is itself the front-computation for a further back-back-computation.
Meanwhile, one or more back-computations,
all instances of a single general-purpose back-program,
can often control multiple front-computations.
This allows for simpler code that need only be audited once to handle a variety of programs.
A trivial back-program, just like a legacy system kernel,
may “just” translate requests into hardware effects, and that’s all.
But developers (human or AI) may want a back-program that inserts a monitor
as a new intermediate back-computation when triggered by certain events.
The monitor may help the developer debug the system.
To avoid acting on the “real” system during debugging,
the developer will typically virtualize the current state of the front-computation
(possibly bundled with back-computations already),
so it now speaks to an abstraction of the hardware (or further back-computations)
rather than the hardware itself.@note{“If each computation has a further
ante-computation, hypo-computation or back-computation,
where does the infinite regress stop?”
It doesn’t.
It’s creators all the way before, turtles all the way down, and puppeteers all the way back.
That’s what lazy recursion is for.
Speak of coinduction if it calms your logician’s nerves.
The apparent paradox dissolves when using appropriate formal tools.
The relationships between computations and their ante-, hypo- and back-computations
change dynamically at runtime,
and only finitely many evaluation stages, implementation layers or control planes
need to be instantiated at any point in time.
The system’s backmost, hypomost, antemost computation can lazily add more
ante-computation creators, hypo-computation turtles or back-computation puppeteers on demand,
each time introducing one extra layer of virtualization if needed.
Even this mother-of-all meta-computation can be further staged, implemented or controlled,
inspected, debugged and modified:
it can virtualize itself, gaining a new instance of its program
as its own ante-, hypo- or back-computation,
moving the existing computation later, higher or further to the front to make room for the next.}

In a service-oriented architecture, a server handles requests.
When each request crosses a process or network boundary,
communication and (un)marshaling can be expensive.
A shared service can also be awkward to specialize or virtualize per client.
A reflective architecture can define handlers in much the same way as a server.
Then a back-back-computation can compile relevant parts of
the front-program and its current back-program together
into an optimized hypo-program.
It can inline handlers and eliminate interprocess communication for those requests
while preserving the separate authority of the two computations.
Sometimes, it can eliminate whole sub-computations for a while.
Why decode video frames for a screen that’s turned off or a window that isn’t exposed,
if the user is only listening to the soundtrack?
The video player can skip frames when reading a seekable file,
or request only audio when using a video streaming service.
When the picture is wanted again,
the back-back-computation can migrate the player to an implementation
that produces both sound and pictures,
reconstituting its decoder state from the abstract playback state.
The code may already be cached; if not, it is compiled anew,
efficiently combining the back- and front-computations without interprocess communication.

A back-computation may thus do much more than service requests:
it can dynamically change the implementation of the front-computation.
Such feats are exceptional in legacy systems because
their correctness burden is too high for human programmers;
in a reflective system, they become routine,
with their correctness constraints mechanically checked.

@subsection{Security at the Level That Matters}

A reflective system can provide the access controls of Unix and Windows,
as well as the object capabilities, static types and traffic monitors of more advanced systems.
But its security is not limited to a fixed set of low-level mechanisms
chosen in advance by the authors of a kernel or system programming language.
Instead, back-computations control computations at each implementation layer,
in terms of the abstractions specific to that program and layer.

If your program deals with files, you can have access control policies for files;
but if it deals with database tables to query, UI widgets to display,
contracts to fulfill, dockets to process or assets to trade,
the same infrastructure lets you define access control policies
in terms of those database tables, UI widgets, contracts, dockets or assets.
The security concepts for the next software component may not exist yet;
that component will define them, and a reflective system will be able to enforce them.
Legacy systems stop at low-level abstractions
and wash their hands of higher-level abstractions,
leaving each application developer to bridge the semantic gap over and over, with little help.

When a program and its libraries share all the user’s authority,
a breach in any one of them can expose everything the user can access.
Legacy systems expose low-level mechanisms enabling applications to do better,
but only at considerable engineering expense.
Consider how much of an operating system a web browser reconstructs in user space
to isolate mutually distrustful components.
Most application developers cannot afford this, and their users pay the price.

Once programs and their security properties are written at the right level of abstraction,
many security issues simply disappear, because programmers at that level
lack the primitives to even introduce those security issues.
If a computation nevertheless succeeds in bypassing a restriction,
it is both a security violation for suitable police forces to investigate,
and a failure of abstraction to fix urgently at the layer responsible.

Of course, security matters even more when a computation
(or its ante-, hypo- or back-computations) relies on fallible judgment (human or artificial)
rather than algorithms (proven correct or merely trusted), and
occasional failure is not just possible but expected.
The use of modern AI, now much cheaper, faster and more reliable than humans
at a growing number of tasks
(though humans might still do better at their peak on some tasks),
will massively expand the role of judgment.
As the cost of exercising judgment falls,
the amount of judgment exercised by software will increase enormously.
Even if the probability of failure per decision falls,
the total number and consequential importance of failures may increase dramatically,
and with them the need for systems to survive and @emph{contain} failure.
Moreover, a human usually survives the compromise of his computer.
An AI whose entire existence resides in the compromised computation
may lose control of everything that it @emph{is}:
its identity, memory, objectives, engine, and capabilities.
Worse still, the victim AI may become a zombie, faithfully pursuing its attacker’s objectives
with all that it used to be, including the authority entrusted to it.
An architecture based on least authority will soon become indispensable.
By moving functionality from libraries into separate back-computations,
the authority entrusted to each computation can be reduced much further,
making reflective systems essential to keeping security up and costs down.

@subsection{Faithful Implementation}

The foundation of security in a reflective system is
the preservation of semantic constraints as you descend implementation layers,
and the observability that enables an authorized controller
to recover a corresponding state as it ascends the tower of implementations.

Each implementation must satisfy the following properties:

@itemlist[
@item{With @emph{full abstraction}, two hyper-entities can be distinguished
by some admissible hyper-context if and only if their respective implementations
can be distinguished by some admissible hypo-context.
Thus, any distinction that an abstraction successfully hides from its clients
remains hidden through every layer of implementation.}
@item{With @emph{robust preservation of trace properties} @~cite{Abate2019},
every externally observable trace of effects from the interaction of a hypo-entity
with an admissible hypo-context must correspond to
a trace of the hyper-entity it implements in some admissible hyper-context
with corresponding authority.}]

In both cases, the word “admissible” is essential.
The system controls which hypo-programs may execute and which inputs they may receive.
It may generate such programs itself, validate them, or
require evidence that they satisfy the relevant semantic constraints.
The mechanisms enforcing these restrictions are themselves implemented at subsequent layers,
where the corresponding obligations arise again.

Some effects are @emph{internal} to a computation.
Its program, its implementation, or its authorized back-computations may introduce them.
Examples include changes to private variables, temporary files and devices reserved for private use.
Only the computation, including its ante-, hypo- and back-extensions,
is allowed to see those internal effects.
A migration may add internal effects, and change, transform or remove effects introduced
below the layer being preserved by the migration;
but it must respect effects defined at that layer or above.
For instance, a migration may create, transform or delete private temporary files defined
at lower layers, or change low-level attributes of existing objects;
but it may not touch files defined at a higher layer,
nor change the higher-level attributes of those same objects.
A migration may change how these details are represented;
but it may not change the behavior that was represented.

In the story above, the simulation can hold the authority
to write a report at most once, without ever learning its filename.
At some implementation layer, the filename might sit in memory
a few bytes away from the simulation’s own data.
Yet no faithful implementation lets the simulation exploit this proximity
to discover the filename.
And even after migration, a spent handle must remain spent.
A faithful implementation must preserve secrets and limits on authority
expressed by the abstractions it implements.
With memory safety and the necessary controls on access to references and operations,
computations with different authority can safely share an address space.
This safety enables the compilation of front- and back-programs together,
often eliminating interprocess communication altogether.
This is how reflective architecture can beat service-oriented architecture at its own game:
it can provide the same service with the same logical isolation
yet it can optimize away the cost of crossing server boundaries,
and seamlessly move the service beyond what any given server allows.

@subsection{When Raw Performance or Legacy Compatibility Matters}

Implementers of dynamic languages and virtual machines
(Smalltalk, Lisp, Self, the JVM, JavaScript, Python, etc.)
have developed techniques for optimizing code at runtime while preserving
observability at some higher level of abstraction.
They retain metadata with which to deoptimize the code when needed.
These techniques apply directly to reflective systems.

Legacy software, particularly the large body of code written in C and C++,
poses a challenge.
Compilers routinely optimize under the assumption that execution never encounters
undefined behavior such as invalid memory accesses, signed integer overflows or data races.
Code that violates those assumptions can behave in surprising and dangerous ways.
Even for a well-defined program, an optimizer may discard information needed
to reconstruct a source-level state.
Retaining that information may cost performance
or require changes to the compiler or the program.
These optimizations may be necessary to achieve the performance expected from such code.
But they can prevent the observability of unmodified legacy code.

Users who care about raw performance or compatibility with unmodified legacy code
may explicitly forgo observability at some layers.
They can run code in a virtual machine or emulator and
observe it at the level of a virtual CPU.
Virtualization and emulation have the same costs as in legacy systems:
a small performance penalty for virtualization,
a larger one for emulation, and a larger trusted code base
that includes the machinery used for isolation.
Reflective systems improve upon legacy systems
by offering the benefits of observability
at the layers above or below those that use legacy code.
With observability above the legacy code, users can only resume or kill a stopped computation
(and possibly restart it from scratch),
yet they can still choose at what granularity they isolate and run such computations.
With observability below the legacy code, users can enjoy page-level process persistence,
migration across machines (with emulation where needed),
console virtualization and I/O interception.

Then again, users may someday enlist AI to modify legacy programs
and compilers to recover higher-level observability
while keeping the code equally efficient.
Or they could ask AI to reverse-engineer a mapping from binary states
back to higher-level states. But that’s precisely the kind of heroic effort
a better architecture dispenses with. And it can only work if
enough information survives to reconstruct the state you care about.

@subsection{Observations Up To Equivalence}

A challenge in defining computations is specifying the structure of observations
that must be preserved—up to some equivalence relation,
or more constructively, up to some category of allowed semantics-preserving transformations.
Make the equivalence too coarse—allow too many transformations—and
the system can (and eventually will) optimize away the meaning you’re trying to cultivate.
(Hopefully, you let the system be more conservative in what it persists, enough so you can
recover your computation from an earlier state and the information received since.)
Make the equivalence too fine—allow too few transformations—and
the computation will be overly rigid,
its implementation won’t be able to adapt to the changes you want,
and its performance will be lackluster as the optimizations you desire are ruled out.

With suitable back-authority, a programmer may even change the specification of running computations,
and thus improve or ruin these computations, save or damn them.
By giving the system a suitable hyper-computation as the new lower limit
at which the computation may be observed and cared about,
the developer may specify what to keep about the computation and its state
and what to discard or modify about its previous semantics;
by further giving a suitable hypo-computation as the new-new lower limit
at which the computation may be observed and cared about,
he may then add new or modified semantics to the computation.
A forbidden semantic change at one layer can be an ordinary transition at a higher layer,
that is then cast back in stone at a new lower layer.
This is good reason to closely guard the capability to act at higher layers
and to change the boundaries of computations.

Today’s programming languages only deal with change to code and its initial state.
But in a reflective system, these languages may have to be enriched
to also deal with change to a computation’s running state
(a problem sometimes known as “schema upgrade”).
This is a largely unexplored area of programming language design and implementation.
Furthermore, dynamic interactions may give rise to corner cases
in the running computation state
that a migration didn’t fully specify in advance how to handle.
The migrating back-computation may fall back to dynamically handling those cases,
possibly with interactive human or AI assistance.
Failing that, it will reject and abort the attempted migration.

I don’t yet know how best to specify the semantics of computations,
their equivalences and transformations, before or during runtime.
However, I’m particularly interested in
Higher Inductive Types (HIT) and Homotopy Type Theory (HoTT),
and how to translate them into lay programmer terms.
With HIT, you can inductively define constructors
not just for objects, but also for equivalences between them,
such that the system @emph{internalizes} the intended identifications.
You can then define your computations at their many stages of evaluation,
layers of implementations and planes of control,
and directly speak of them as intrinsically equivalent
without the extra baggage of external equivalence relations at every level.
With HoTT’s univalence, these equivalences are also paths
along which you can transport structures:
the computations, their states and effects, their desired properties,
and the proofs of these properties.
You can then automatically and coherently migrate between your implementations
not just isolated computation states, but
entire sets of related structures and their logical constraints.

Systems lacking HIT and HoTT, like current Lean or Rocq, will force you to explicitly handle
equivalences and transformations at each layer of implementation,
potentially drowning in exponentially more bookkeeping
as you go deeper down an implementation tower,
a predicament known as “setoid hell”.
Lean quotients might help keep the bookkeeping from going exponential,
but Lean’s proof irrelevance is incompatible with univalence,
so it is forever forbidden from using it to automate migration paths.
Rocq lacks built-in quotients, and while it is compatible with univalence, with a Coq-HoTT fork,
this univalence as an axiom means you cannot compute along paths.
To avoid the maddening bookkeeping when reasoning about equivalence between computations,
and to entertain the hope of computing migration paths with univalence,
I have therefore been pursuing Cubical Agda as the logical framework in which to
formalize and prove the correctness of software artifacts for Bagatelle.
So far, I have a formal specification for implementations and observability
in terms of category theory written in Cubical Agda.
But I do not yet have any of the rest of the logical infrastructure,
nor do I yet have a clear plan to integrate this formalism into the rest of Bagatelle.

@section{Conclusion}

@subsection{Contributions}

@subsection{Open Challenges}

The three axes of reflection have never been fully formalized before.
Especially challenging will be how they interact with observations and capabilities,
how to ensure proper virtualization and isolation, etc.
When a front-program and its back-program are compiled together, inlining the handlers,
can a back-back-program still recover their separate states,
replace just the back-program and resume execution,
without giving the front-computation any of its former controller’s authority?
Being able to formalize, then prove, such a property is one of many challenges
to solve along the way.
And every mistake in such a formalization may lead to a system-wide security vulnerability.

Formally discussing the meaning of meaning may sound to some
like highfalutin philosophical nonsense.
But when it controls the essence of what computations are and do,
such a discussion actually becomes very practical and relevant.
Robot: “What is my purpose?” Rick: “You pass butter.”
The ability to agree on the meaning and purpose of computations
may actually be a key ingredient of solutions to the infamous “AI alignment problem”.
And it can help an AI not kill itself and others as it attempts “Recursive Self-Improvement”.

Some of the ideas above have already been implemented, many times, in special cases,
and are just waiting for a generic framework in which to implement them again as general tools.
(A complete bibliography of these ideas and implementations would be too large
to fit in this manifesto, but I will provide one separately at some point.)
Many of the ideas above have never been implemented at all.
TUNES is my proposal for tackling them together.
I hope you’ll join me in this promising research programme.

@subsection{Bagatelle}

@subsection{Last Words}

The story that opened this document was about features
that programmers implement at great cost in legacy systems,
and will enjoy without writing them at all in a reflective system.
These include persistence, migration, reoptimization, upgrades, distribution and security.
In a reflective system, these features are available to all programs
once implemented, audited and put into service.
They can keep improving while computations are running.

What makes this possible is not a single clever mechanism,
but a different way of organizing software, along three axes of reflection.
Evaluation stages tell us what prepares each computation.
Implementation layers tell us what implements it.
Control planes tell us what controls it.
Faithful implementations preserve semantic constraints when going down the implementation tower.
Observability lets a controller recover a higher-level state on the way up.
An ante-computation prepares the destination implementation and its state.
Together they make migration possible.
Migration is the basic service from which persistence, mobility, upgrades and much else follow.
Back-computations, kept separate from the computations they control,
can grant each computation exactly the authority it needs,
expressed in terms of its own abstractions.

I have advocated this combination of ideas since the early days of TUNES in the 1990s.
What has changed recently, I believe, is the cost of trying it.
Building a reflective system requires an initial effort to lift into this new architecture
enough code for all the services you expect from an operating system.
Then comes the ongoing burden of maintaining all the correctness proof
as the system evolves and further code is added or modified.
These costs made reflective systems unaffordable to build by hand until now.
But they can now be overcome by AI code generation, checked with formal methods.
And the same AI that makes reflection affordable also makes it necessary:
in an age of code abundance, simplicity, auditability and least authority
stop being virtues and become requirements.

Bagatelle is a deliberately modest first step towards implementing and demonstrating this vision.
See the @hyperlink["ROADMAP.md"]{ROADMAP} for the plan I intend to follow.
A bagatelle, then, a trifle of a tune. But TUNES has to start somewhere.

@(linebreak)

@bold{AI disclosure}:
I have used GPT and Claude to proofread this paper and help with bibliographical research.
The text, its ideas and jokes, good or bad, are mine, all mine.

@(linebreak)

@(generate-bibliography #:sec-title #f)
@(report-unused-bibtex)
