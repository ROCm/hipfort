######################################################
# Determine and set the Fortran compiler flags we want 
######################################################

###################################################
# Helper used below to probe compiler flag support.
###################################################
INCLUDE(${CMAKE_MODULE_PATH}/SetCompileFlag.cmake)


#########################################################
# The flags chosen below are appended to normal variables that hide the
# cache entries, on every configure. The cache keeps the value given with
# -DCMAKE_Fortran_FLAGS_RELEASE=... (or the CMake default), so a reconfigure
# does not append the flags again.
#########################################################

########################################################################
# Determine the appropriate flags for this compiler for each build type.
# For each option type, a list of possible flags is given that work
# for various compilers.  The first flag that works is chosen.
# If none of the flags work, nothing is added (unless the REQUIRED 
# flag is given in the call).  This way unknown compilers are supported.
#######################################################################

#####################
### GENERAL FLAGS ###
#####################

IF(NOT CMAKE_Fortran_COMPILER_ID MATCHES "Cray")

option(BUILD_NATIVE "Enable optimizations that make the binaries non-portable" OFF)
if(BUILD_NATIVE)
  # There is some bug where -march=native doesn't work on Mac
  IF(APPLE)
      SET(GNUNATIVE "-mtune=native")
  ELSE()
      SET(GNUNATIVE "-march=native")
  ENDIF()
  # Optimize for the host's architecture
  SET_COMPILE_FLAG(CMAKE_Fortran_FLAGS "${CMAKE_Fortran_FLAGS}"
                   Fortran "-xHost"        # Intel
                           "/QxHost"       # Intel Windows
                           ${GNUNATIVE}    # GNU
                           "-tp=host"      # Portland Group
                  )
endif()

ENDIF(NOT CMAKE_Fortran_COMPILER_ID MATCHES "Cray")

###################
### DEBUG FLAGS ###
###################

# NOTE: debugging symbols (-g or /debug:full) are already on by default

# Turn on all warnings 
SET_COMPILE_FLAG(CMAKE_Fortran_FLAGS_DEBUG "${CMAKE_Fortran_FLAGS_DEBUG}"
                 Fortran "-warn all" # Intel
                         "-m2"       # HPE Cray
                         "/warn:all" # Intel Windows
                         "-Wall"     # GNU
                                     # Portland Group (on by default)
                )

# Traceback
IF(NOT CMAKE_Fortran_COMPILER_ID MATCHES "Cray")
SET_COMPILE_FLAG(CMAKE_Fortran_FLAGS_DEBUG "${CMAKE_Fortran_FLAGS_DEBUG}"
                 Fortran "-traceback"   # Intel/Portland Group
                         "/traceback"   # Intel Windows
                         "-fbacktrace"  # GNU (gfortran)
                         "-ftrace=full" # GNU (g95)
                )
ENDIF(NOT CMAKE_Fortran_COMPILER_ID MATCHES "Cray")

# Check array bounds
SET_COMPILE_FLAG(CMAKE_Fortran_FLAGS_DEBUG "${CMAKE_Fortran_FLAGS_DEBUG}"
                 Fortran "-check bounds"  # Intel
                         "-hbounds"       # HPE Cray
                         "/check:bounds"  # Intel Windows
                         "-fcheck=bounds" # GNU (New style)
                         "-fbounds-check" # GNU (Old style)
                         "-Mbounds"       # Portland Group
                )

#####################
### TESTING FLAGS ###
#####################

# Optimizations
SET(CMAKE_Fortran_FLAGS_TESTING "${CMAKE_Fortran_FLAGS_RELWITHDEBINFO}" CACHE STRING
    "Flags used by the Fortran compiler during TESTING builds.")

#####################
### RELEASE FLAGS ###
#####################

# NOTE: aggressive optimizations (-O3) are already turned on by default

IF(NOT CMAKE_Fortran_COMPILER_ID MATCHES "Cray")

# Unroll loops
SET_COMPILE_FLAG(CMAKE_Fortran_FLAGS_RELEASE "${CMAKE_Fortran_FLAGS_RELEASE}"
                 Fortran "-funroll-loops" # GNU
                         "-unroll"        # Intel
                         "/unroll"        # Intel Windows
                         "-Munroll"       # Portland Group
                )

# Inline functions
SET_COMPILE_FLAG(CMAKE_Fortran_FLAGS_RELEASE "${CMAKE_Fortran_FLAGS_RELEASE}"
                 Fortran "-inline"            # Intel
                         "/Qinline"           # Intel Windows
                         "-finline-functions" # GNU
                         "-Minline"           # Portland Group
                )

# Interprocedural (link-time) optimizations
SET_COMPILE_FLAG(CMAKE_Fortran_FLAGS_RELEASE "${CMAKE_Fortran_FLAGS_RELEASE}"
                 Fortran "-ipo"     # Intel
                         "/Qipo"    # Intel Windows
                         "-flto"    # GNU
                         "-Mipa"    # Portland Group
                )

# Single-file optimizations
SET_COMPILE_FLAG(CMAKE_Fortran_FLAGS_RELEASE "${CMAKE_Fortran_FLAGS_RELEASE}"
                 Fortran "-ip"  # Intel
                         "/Qip" # Intel Windows
                )

# Vectorize code
SET_COMPILE_FLAG(CMAKE_Fortran_FLAGS_RELEASE "${CMAKE_Fortran_FLAGS_RELEASE}"
                 Fortran "-vec"   # Intel
                         "/Qvec"  # Intel Windows
                         "-Mvect" # Portland Group
                )

ENDIF(NOT CMAKE_Fortran_COMPILER_ID MATCHES "Cray")
