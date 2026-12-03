# The download is named after the version and installed as DDS.h.
#
# vcpkg keeps one downloads folder for every version of every port. Asked for
# "DDS.h" while a DDS.h with another hash is already cached there, it saves the
# new file as DDS-<hash>.h -- and installing ${ARCHIVE} under its own name then
# ships a header nothing includes. Every consumer fails with C1083 on DDS.h.
vcpkg_download_distfile(ARCHIVE
    URLS "https://raw.githubusercontent.com/microsoft/DirectXTex/${VERSION}/DirectXTex/DDS.h"
    FILENAME "mo2-dds-header-${VERSION}-DDS.h"
    SHA512 fb94b96693bbe7f80548d3a8d19497a2c8173313bc1fc488a881d19ec0920efa8fb589898ec891d551481d3b4521bd6863495c2c79575caae65288e55a05779b
)

vcpkg_download_distfile(LICENSE
    URLS "https://raw.githubusercontent.com/microsoft/DirectXTex/${VERSION}/LICENSE"
    FILENAME "mo2-dds-header-${VERSION}-LICENSE"
    SHA512 1d0688424f69c0e7322aeb720e4e28d9af3b5a7a2dc18b8b198156e377a61a6e05bc824528fca0f8e61ac39b137a028029ff82e5229ad400a3cc22e2bdb687ad
)

file(INSTALL ${ARCHIVE} DESTINATION ${CURRENT_PACKAGES_DIR}/include/DDS RENAME DDS.h)
file(INSTALL ${CMAKE_CURRENT_LIST_DIR}/mo2-dds-header-config.cmake DESTINATION ${CURRENT_PACKAGES_DIR}/share/mo2-dds-header)
vcpkg_install_copyright(FILE_LIST "${LICENSE}")
