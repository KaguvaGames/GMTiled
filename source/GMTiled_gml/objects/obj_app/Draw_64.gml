if (film != "") exit;
if (testing) {
    draw_text(20, 20, "Self-test: " + string(global.test.pass) + " passed, " + string(global.test.fail) + " failed" + (global.test.done ? ", finished" : ""));
}
else if (benching) bench_gui();
else demo_gui();
