// Export function metadata and optional local pseudocode. Run inside a private Ghidra project.
// @category Bloodline
import ghidra.app.script.GhidraScript;
import ghidra.app.decompiler.DecompInterface;
import ghidra.app.decompiler.DecompileResults;
import ghidra.program.model.listing.Function;
import ghidra.program.model.listing.FunctionIterator;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.io.BufferedWriter;

public class ExportFunctionInventory extends GhidraScript {
    private String csv(String value) {
        return "\"" + value.replace("\"", "\"\"") + "\"";
    }

    @Override
    public void run() throws Exception {
        String[] args = getScriptArgs();
        if (args.length < 1 || args.length > 2) {
            printerr("Pass a new output CSV path and optionally a local pseudocode output path.");
            return;
        }
        Path output = Path.of(args[0]);
        Path pseudocode = args.length == 2 ? Path.of(args[1]) : null;
        DecompInterface decompiler = new DecompInterface();
        boolean decompilerReady = pseudocode != null && decompiler.openProgram(currentProgram);
        try (BufferedWriter writer = Files.newBufferedWriter(output,
                StandardOpenOption.CREATE_NEW, StandardOpenOption.WRITE)) {
            writer.write("entry,name,bodyAddresses,thunk,symbolSource\n");
            BufferedWriter sourceWriter = pseudocode == null ? null : Files.newBufferedWriter(pseudocode,
                StandardOpenOption.CREATE_NEW, StandardOpenOption.WRITE);
            if (sourceWriter != null) {
                sourceWriter.write("/* Ghidra-generated pseudocode for local analysis only. Not recovered source. */\n\n");
            }
            FunctionIterator functions = currentProgram.getFunctionManager().getFunctions(true);
            try {
                while (functions.hasNext()) {
                    monitor.checkCancelled();
                    Function function = functions.next();
                    writer.write(csv(function.getEntryPoint().toString()) + "," +
                        csv(function.getName()) + "," + function.getBody().getNumAddresses() + "," +
                        function.isThunk() + "," + csv(function.getSymbol().getSource().toString()) + "\n");
                    if (sourceWriter != null && decompilerReady) {
                        DecompileResults result = decompiler.decompileFunction(function, 30, monitor);
                        sourceWriter.write("/* " + function.getEntryPoint() + " " + function.getName().replace("*/", "* /") + " */\n");
                        if (result.decompileCompleted() && result.getDecompiledFunction() != null) {
                            sourceWriter.write(result.getDecompiledFunction().getC());
                        } else {
                            sourceWriter.write("/* decompilation unavailable: " + result.getErrorMessage().replace("*/", "* /") + " */\n");
                        }
                        sourceWriter.write("\n\n");
                    }
                }
            } finally {
                if (sourceWriter != null) sourceWriter.close();
            }
        }
        if (pseudocode != null && !decompilerReady) {
            printerr("Ghidra decompiler failed to initialize. Pseudocode file was created with no function bodies.");
        }
        decompiler.dispose();
        println("Function metadata exported to " + output);
        if (pseudocode != null) println("Local pseudocode exported to " + pseudocode);
    }
}
