## NB: If racket complains about some modules missing, try: make prerequisites

# Default target: the latest slides
all: view

# Default slides: the next talk
#slides: slides-2027-substrates

.DUMMY: all pdf view \
  preslides slides \
  bagatelle-substrates2027 bagatelle-substrates2027.view \
  slides-2027-substrates \
  links \
  %.preview %.view

UNAME_S := $(shell uname -s)
ifeq ($(UNAME_S),Linux)
PDFVIEWER=xpdf -z width -fullscreen # foo.pdf $(P) ## at least xpdf 3.04 uses $(P) and no :$(P)
#PDFVIEWER=evince --presentation # --page-index $(P) foo.pdf
endif
ifeq ($(UNAME_S),Darwin)
PDFVIEWER=open
endif

# Main dish: The Substrates 2027 paper
bagatelle-substrates2027: build/bagatelle-substrates2027.pdf
bagatelle-substrates2027.view: build/bagatelle-substrates2027.pdf
	$(PDFVIEWER) $< $P
build/bagatelle-substrates2027.pdf: bagatelle-substrates2027.scrbl bagatelle.bib
	scribble --dest build --pdf bagatelle-substrates2027.scrbl
build/bagatelle-substrates2027.tex: bagatelle-substrates2027.scrbl bagatelle.bib
	scribble --dest build --latex bagatelle-substrates2027.scrbl
view: bagatelle-substrates2027.view
slides-2021-scheme-workshop.view: slides-2021-scheme-workshop.rkt
pdf: build/bagatelle-substrates2027.pdf

links:
	ln -s ../../poof/util/bibtex-unused.rkt .
