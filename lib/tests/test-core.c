#include <glib.h>

void register_common_tests(void);
void register_metadata_tests(void);
void register_musicbrainz_tests(void);
void musicbrainz_tests_setup(void);
void musicbrainz_tests_teardown(void);

int main(int argc, char **argv) {
    g_test_init(&argc, &argv, NULL);
    register_common_tests();
    register_metadata_tests();
    musicbrainz_tests_setup();
    register_musicbrainz_tests();

    int result = g_test_run();
    musicbrainz_tests_teardown();
    return result;
}
