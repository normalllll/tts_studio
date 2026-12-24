// audiocpp_gguf: writes the GGUF file of a model. Studio runs it when it installs Irodori-TTS, and TTS
// Studio Tools for the conversions on the command line. The work is audio.cpp's own program, compiled
// with its main renamed; it runs after the libraries beside this file are loaded and checked.

#include "libraries.h"

#include <iostream>
#include <string>

int audiocpp_gguf_main(int argc, char **argv);

int main(int argc, char **argv) {
    studio::restrict_library_search();
    try {
        if (argc == 2 && std::string(argv[1]) == "--check-libraries") {
            std::cout << studio::check_libraries() << std::endl;
            return 0;
        }
        studio::load_libraries();
    } catch (const std::exception &error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
    return audiocpp_gguf_main(argc, argv);
}
