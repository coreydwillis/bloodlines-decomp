// Disable broad signature scanning for embedded images and media in the Bloodline code workflow.
// @category Bloodline
import ghidra.app.plugin.core.analysis.AutoAnalysisManager;
import ghidra.app.services.Analyzer;
import ghidra.app.util.headless.HeadlessScript;
import ghidra.framework.options.Options;
import ghidra.program.model.listing.Program;

public class DisableEmbeddedMediaAnalyzer extends HeadlessScript {
    private static final String ANALYZER_NAME = "Embedded Media";

    @Override
    public void run() throws Exception {
        AutoAnalysisManager manager = AutoAnalysisManager.getAnalysisManager(currentProgram);
        Analyzer analyzer = manager.getAnalyzer(ANALYZER_NAME);
        if (analyzer == null) {
            throw new IllegalStateException("Ghidra did not register the " + ANALYZER_NAME + " analyzer");
        }

        Options options = currentProgram.getOptions(Program.ANALYSIS_PROPERTIES);
        if (!options.isRegistered(ANALYZER_NAME)) {
            throw new IllegalStateException("Ghidra did not register the " + ANALYZER_NAME + " option");
        }
        options.setBoolean(ANALYZER_NAME, false);
        manager.initializeOptions(options);
        if (options.getBoolean(ANALYZER_NAME, true)) {
            throw new IllegalStateException("Ghidra kept the " + ANALYZER_NAME + " analyzer enabled");
        }

        println("Disabled Embedded Media analyzer for function-focused Bloodline analysis.");
    }
}
