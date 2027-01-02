// Export function metadata and optional local pseudocode. Run inside a private Ghidra project.
// @category Bloodline
import ghidra.app.script.GhidraScript;
import ghidra.app.decompiler.DecompInterface;
import ghidra.app.decompiler.DecompileResults;
import ghidra.program.model.address.Address;
import ghidra.program.model.address.AddressRange;
import ghidra.program.model.address.AddressRangeIterator;
import ghidra.program.model.listing.Function;
import ghidra.program.model.listing.FunctionIterator;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.io.BufferedWriter;
import java.security.MessageDigest;

public class ExportFunctionInventory extends GhidraScript {
    private String csv(String value) {
        return "\"" + value.replace("\"", "\"\"") + "\"";
    }

    private String bodySha256(Function function) throws Exception {
        MessageDigest digest = MessageDigest.getInstance("SHA-256");
        AddressRangeIterator ranges = function.getBody().getAddressRanges();
        byte[] buffer = new byte[8192];
        while (ranges.hasNext()) {
            AddressRange range = ranges.next();
            long remaining = range.getLength();
            Address address = range.getMinAddress();
            while (remaining > 0) {
                int count = (int) Math.min(buffer.length, remaining);
                currentProgram.getMemory().getBytes(address, buffer, 0, count);
                digest.update(buffer, 0, count);
                address = address.add(count);
                remaining -= count;
            }
        }
        StringBuilder result = new StringBuilder();
        for (byte value : digest.digest()) result.append(String.format("%02x", value & 0xff));
        return result.toString();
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
            writer.write("entry,name,bodyAddresses,bodySha256,thunk,symbolSource\n");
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
                        bodySha256(function) + "," +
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
