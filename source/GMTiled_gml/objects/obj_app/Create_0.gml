// The self-test, or the demo.
if (os_browser == browser_not_a_browser) exception_unhandled_handler(function(e) {
    // write it down and stop, instead of a window that waits for somebody
    var f = file_text_open_write("gmtiled_error.txt");
    file_text_write_string(f, "RESULT=FAIL " + e.longMessage);
    file_text_close(f);
    show_debug_message("[gmtiled] RESULT=FAIL " + e.longMessage);
    return 1;
});
testing = demo_switch("autotest");
benching = !testing && demo_switch("bench");
if (testing) test_begin();
else if (benching) bench_begin();
else demo_begin(demo_switch("shots"));
film = !testing && !benching && os_browser == browser_not_a_browser ? environment_get_variable("GMTILED_FILM") : "";
if (film != "") {
    model_end();
    model_film_begin(film);
}
