# Writes the identity of every library as a C++ initializer list: its name, group, size and the PE header
# fields that change with every link. libraries.cpp reads the same fields.
#   cmake -DOUTPUT=<file> -DLIBRARIES=<group>|<path>;... -P library_list.cmake
set(content "")
foreach(library IN LISTS LIBRARIES)
    string(REPLACE "|" ";" parts "${library}")
    list(GET parts 0 group)
    list(GET parts 1 path)
    get_filename_component(name "${path}" NAME)
    file(SIZE "${path}" size)
    file(READ "${path}" offset OFFSET 60 LIMIT 4 HEX)
    string(REGEX REPLACE "(..)(..)(..)(..)" "0x\\4\\3\\2\\1" offset "${offset}")
    math(EXPR stamp_offset "${offset} + 8")
    math(EXPR image_offset "${offset} + 80")
    file(READ "${path}" stamp OFFSET ${stamp_offset} LIMIT 4 HEX)
    file(READ "${path}" image OFFSET ${image_offset} LIMIT 12 HEX)
    string(APPEND content "{L\"${name}\", Group::${group}, ${size}, \"${stamp}${image}\"},\n")
endforeach()
file(WRITE "${OUTPUT}" "${content}")
