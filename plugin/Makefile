CXX      := g++
CXXFLAGS := -shared -fPIC -O2 -std=c++23 -Wall -Wextra $(subst -I,-isystem ,$(shell pkg-config --cflags hyprland))
TARGET   := gridline-spark.so
SRC      := gridline-spark.cpp

PREFIX   ?= $(HOME)/.local
LIBDIR   ?= $(PREFIX)/lib/gridline

.PHONY: all install uninstall clean

all: $(TARGET)

$(TARGET): $(SRC)
	$(CXX) $(CXXFLAGS) -o $@ $<

install: $(TARGET)
	install -d "$(DESTDIR)$(LIBDIR)"
	install -m 755 "$(TARGET)" "$(DESTDIR)$(LIBDIR)/$(TARGET)"

uninstall:
	rm -f "$(DESTDIR)$(LIBDIR)/$(TARGET)"
	-rmdir --ignore-fail-on-non-empty "$(DESTDIR)$(LIBDIR)" 2>/dev/null || true

clean:
	rm -f $(TARGET)
